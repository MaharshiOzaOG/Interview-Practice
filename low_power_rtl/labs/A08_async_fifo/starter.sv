// Lab A08 · YOUR CODE.  Run: ./run.sh A08
module async_fifo (input  logic       wclk, wrst_n, winc,
                   input  logic [7:0] wdata,
                   output logic       wfull,
                   input  logic       rclk, rrst_n, rinc,
                   output logic [7:0] rdata,
                   output logic       rempty);

  logic [7:0] mem [0:7];                      // 8 entries x 8 bits

  logic [3:0] wbin, wgray, wbin_next, wgray_next;   // 4-bit pointers (1 extra bit)
  logic [3:0] rbin, rgray, rbin_next, rgray_next;
  logic [3:0] rgray_m, rgray_sync;            // rgray synced into wclk
  logic [3:0] wgray_m, wgray_sync;            // wgray synced into rclk

  // Step 1: write pointer (next values + flops on wclk)
  // TODO

  // Step 2: write the memory
  // TODO

  // Step 3: read pointer (next values + flops on rclk) and rdata
  // TODO

  // Step 4: two synchronizers
  // TODO

  // Step 5: rempty (rclk, reset to 1) and wfull (wclk, reset to 0)
  // TODO
endmodule
