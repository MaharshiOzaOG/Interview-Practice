// Lab A08 · SOLUTION
module async_fifo (input  logic       wclk, wrst_n, winc,
                   input  logic [7:0] wdata,
                   output logic       wfull,
                   input  logic       rclk, rrst_n, rinc,
                   output logic [7:0] rdata,
                   output logic       rempty);

  logic [7:0] mem [0:7];

  logic [3:0] wbin, wgray, wbin_next, wgray_next;
  logic [3:0] rbin, rgray, rbin_next, rgray_next;
  logic [3:0] rgray_m, rgray_sync;
  logic [3:0] wgray_m, wgray_sync;

  // ---------- Step 1: write pointer ----------
  assign wbin_next  = wbin + (winc & ~wfull);
  assign wgray_next = wbin_next ^ (wbin_next >> 1);

  always_ff @(posedge wclk or negedge wrst_n)
    if (!wrst_n) begin wbin <= '0;        wgray <= '0;         end
    else         begin wbin <= wbin_next; wgray <= wgray_next; end

  // ---------- Step 2: write the memory ----------
  always_ff @(posedge wclk)
    if (winc & ~wfull) mem[wbin[2:0]] <= wdata;

  // ---------- Step 3: read pointer + data ----------
  assign rbin_next  = rbin + (rinc & ~rempty);
  assign rgray_next = rbin_next ^ (rbin_next >> 1);

  always_ff @(posedge rclk or negedge rrst_n)
    if (!rrst_n) begin rbin <= '0;        rgray <= '0;         end
    else         begin rbin <= rbin_next; rgray <= rgray_next; end

  assign rdata = mem[rbin[2:0]];

  // ---------- Step 4: synchronizers ----------
  always_ff @(posedge wclk or negedge wrst_n)           // read ptr → write side
    if (!wrst_n) begin rgray_m <= '0;    rgray_sync <= '0;      end
    else         begin rgray_m <= rgray; rgray_sync <= rgray_m; end

  always_ff @(posedge rclk or negedge rrst_n)           // write ptr → read side
    if (!rrst_n) begin wgray_m <= '0;    wgray_sync <= '0;      end
    else         begin wgray_m <= wgray; wgray_sync <= wgray_m; end

  // ---------- Step 5: flags ----------
  always_ff @(posedge rclk or negedge rrst_n)
    if (!rrst_n) rempty <= 1'b1;
    else         rempty <= (rgray_next == wgray_sync);

  always_ff @(posedge wclk or negedge wrst_n)
    if (!wrst_n) wfull <= 1'b0;
    else         wfull <= (wgray_next == {~rgray_sync[3:2], rgray_sync[1:0]});
endmodule
