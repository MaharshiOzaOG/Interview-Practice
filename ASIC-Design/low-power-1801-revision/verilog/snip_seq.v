    dut.r.q = 0;                // start the counter at 0 (no reset here)
    repeat (5) @(posedge clk); #1    show("running       ");
    // power down: Clock off, Isolate, Save, Off
    clk_en = 0;                  #20 show("1 clock off   ");
    iso_en = 1;                  #10 show("2 isolate     ");
    save = 1; #5 save = 0;       #5  show("3 save        ");
    pso = 1;                     #20 show("4 switch off  ");
    #50                              show("   ...off...  ");
    // power up: On, Restore, de-Isolate, Clock on
    pso = 0; wait (ack);         #1  show("1 on, ack=1   ");
    restore = 1; #5 restore = 0; #5  show("2 restore     ");
    iso_en = 0;                  #10 show("3 de-isolate  ");
    clk_en = 1; repeat (3) @(posedge clk); #1 show("4 clock on    ");
