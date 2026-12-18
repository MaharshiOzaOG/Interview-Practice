`timescale 1ns/1ps
// Lab 10 - Hierarchical UPF: two cores, one IP-level UPF, one integration bug
// Guide link: course guide §17.1 (hierarchical UPF, load_upf -scope).
//
// The core is an IP with its OWN UPF (core.upf), written once at the core's
// scope and loaded twice by the cluster UPF:
//
//   # core.upf  (scope = one core instance)
//   create_supply_port VDD ; create_supply_port VSS
//   create_supply_net  VDD ; create_supply_net  VSS
//   connect_supply_net VDD -ports VDD ; connect_supply_net VSS -ports VSS
//   create_supply_set  SS_CORE -function {power VDD} -function {ground VSS}
//   create_power_domain PD_CORE -include_scope -supply {primary SS_CORE}
//   set_isolation iso_out -domain PD_CORE -applies_to outputs -clamp_value 0 \
//       -isolation_signal iso_en -isolation_sense high -location parent
//
//   # cluster.upf  (scope = cluster)
//   load_upf core.upf -scope u_core0
//   load_upf core.upf -scope u_core1
//   create_power_switch SW_C0 -input_supply_port {vin VDD_CL} \
//       -output_supply_port {vout VDD_C0} -control_port {en pmu__sw0__en} \
//       -on_state {on vin {en}}
//   create_power_switch SW_C1 ... -output_supply_port {vout VDD_C1} ...
//   connect_supply_net VDD_C0 -ports {u_core0/VDD}     # BUG=1 swaps these two lines
//   connect_supply_net VDD_C1 -ports {u_core1/VDD}
//
// Each core.upf checks clean on its own. The bug lives only in the parent:
// with BUG = 1 the cluster wires VDD_C1 to u_core0 and VDD_C0 to u_core1.
// In this RTL model the "supply" of each core is a vdd_on wire, so the swap
// is the two assigns marked BUG below.

// PMU channel: the fixed sequence from Lab 5 (isolate -> off ... on -> ack -> reset -> release)
module pmu_ch (
  input  wire clk, rst_n, sleep_req, wake_req, pwr_ack,
  output reg  iso_en, sw_en, pd_rst_n,
  output reg  [2:0] state
);
  localparam RUN = 3'd0, OFF = 3'd1, SLEEP = 3'd2, ON = 3'd3, RST = 3'd4, REL = 3'd5;
  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin
      state <= RUN; iso_en <= 1'b0; sw_en <= 1'b1; pd_rst_n <= 1'b1;
    end else case (state)
      RUN:   if (sleep_req) begin iso_en <= 1'b1; state <= OFF; end
      OFF:   begin sw_en <= 1'b0; state <= SLEEP; end
      SLEEP: if (wake_req) begin sw_en <= 1'b1; state <= ON; end
      ON:    if (pwr_ack) begin pd_rst_n <= 1'b0; state <= RST; end
      RST:   begin pd_rst_n <= 1'b1; state <= REL; end
      REL:   begin iso_en <= 1'b0; state <= RUN; end
      default: state <= RUN;
    endcase
endmodule

// Power switch: ack 3 cycles after the enable rises; off at once.
module power_switch (input wire clk, input wire sw_en, output wire pwr_ack);
  reg [2:0] chain = 3'b111;
  always @(posedge clk or negedge sw_en)
    if (!sw_en) chain <= 3'b000;
    else        chain <= {chain[1:0], 1'b1};
  assign pwr_ack = chain[2];
endmodule

// The core IP: a counter. Loses its state (X) when its supply is off.
module core (input wire clk, input wire vdd_on, input wire rst_n,
             input wire [7:0] seed, output wire [7:0] data);
  reg [7:0] cnt;
  always @(posedge clk or negedge vdd_on or negedge rst_n)
    if (!vdd_on)     cnt <= 8'hxx;
    else if (!rst_n) cnt <= seed;
    else             cnt <= cnt + 8'd1;
  assign data = vdd_on ? cnt : 8'hxx;
endmodule

module cluster #(parameter BUG = 1) (
  input  wire        clk, rst_n, sleep1, wake1,
  output wire        iso0, iso1, sw0, sw1, ack0, ack1, vdd_core0, vdd_core1,
  output wire [7:0]  d0_raw, d1_raw, d0_iso, d1_iso,
  output reg  [11:0] l2_acc
);
  wire rst0_n, rst1_n;
  wire [2:0] st0, st1;
  // core 0 is never asked to sleep in this test; core 1 sleeps and wakes
  pmu_ch u_pmu0 (.clk(clk), .rst_n(rst_n), .sleep_req(1'b0), .wake_req(1'b0), .pwr_ack(ack0),
                 .iso_en(iso0), .sw_en(sw0), .pd_rst_n(rst0_n), .state(st0));
  pmu_ch u_pmu1 (.clk(clk), .rst_n(rst_n), .sleep_req(sleep1), .wake_req(wake1), .pwr_ack(ack1),
                 .iso_en(iso1), .sw_en(sw1), .pd_rst_n(rst1_n), .state(st1));
  power_switch u_sw0 (.clk(clk), .sw_en(sw0), .pwr_ack(ack0));   // drives net VDD_C0
  power_switch u_sw1 (.clk(clk), .sw_en(sw1), .pwr_ack(ack1));   // drives net VDD_C1

  // connect_supply_net: which switched net reaches which core's VDD port
  assign vdd_core0 = BUG ? ack1 : ack0;   // BUG: VDD_C1 -> u_core0/VDD
  assign vdd_core1 = BUG ? ack0 : ack1;   // BUG: VDD_C0 -> u_core1/VDD

  core u_core0 (.clk(clk), .vdd_on(vdd_core0), .rst_n(rst_n & rst0_n), .seed(8'h00), .data(d0_raw));
  core u_core1 (.clk(clk), .vdd_on(vdd_core1), .rst_n(rst_n & rst1_n), .seed(8'h80), .data(d1_raw));

  // isolation from core.upf, -location parent, one per instance
  assign d0_iso = iso0 ? 8'h00 : d0_raw;
  assign d1_iso = iso1 ? 8'h00 : d1_raw;

  always @(posedge clk or negedge rst_n)      // always-on L2: consumes both cores' outputs
    if (!rst_n) l2_acc <= 12'd0;
    else        l2_acc <= l2_acc + {4'd0, d0_iso} + {4'd0, d1_iso};
endmodule
