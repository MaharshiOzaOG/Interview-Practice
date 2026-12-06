// Tiny PMU: one step per clock. sleep_req = 1 -> power down, 0 -> up
module pmu (input clk, rst_n, sleep_req, sw_ack,
            output reg clk_en, iso_en, save, restore, pso,
            output reg [2:0] st);
  localparam RUN = 0, CLK_OFF = 1, ISO_ON = 2, SAVE = 3,
             OFF = 4, WAKE = 5, RESTORE = 6, ISO_OFF = 7;
  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin
      st <= RUN; {clk_en, iso_en, save, restore, pso} <= 5'b10000;
    end else begin
      save <= 0; restore <= 0;                    // one-cycle pulses
      case (st)
        RUN:     if (sleep_req) begin clk_en <= 0; st <= CLK_OFF; end
        CLK_OFF: begin iso_en <= 1; st <= ISO_ON; end   // C done -> I
        ISO_ON:  begin save   <= 1; st <= SAVE;   end   // I done -> S
        SAVE:    begin pso    <= 1; st <= OFF;    end   // S done -> O
        OFF:     if (!sleep_req && !sw_ack)             // really off?
                   begin pso <= 0; st <= WAKE; end      // O(n)
        WAKE:    if (sw_ack) begin restore <= 1; st <= RESTORE; end // R
        RESTORE: begin iso_en <= 0; st <= ISO_OFF; end  // de-I
        ISO_OFF: begin clk_en <= 1; st <= RUN;    end   // C
      endcase
    end
endmodule
