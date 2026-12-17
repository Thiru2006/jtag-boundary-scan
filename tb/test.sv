`timescale 1ns/1ps
module test;
    reg tck=1,tms=1,tdi=0,trst_n=1;
    reg [1:0] func=2'b10;
    wire [1:0] drive;
    reg [1:0] sense;
    wire tdo;
    integer fault=0, clocks=0;
    reg trace_on=0;

    tap dut(tck,tms,tdi,trst_n,func,sense,drive,tdo);

    // Single board fault per run. These models stay outside the TAP RTL.
    always @* case(fault)
        1: sense=drive & 2'b10;
        2: sense=drive | 2'b01;
        3: sense=drive & 2'b01;
        4: sense=drive | 2'b10;
        5: sense={2{&drive}};
        6: sense={drive[0],drive[1]};
        default: sense=drive;
    endcase

    task pulse(input m,input d);
        begin
            tms=m; tdi=d; #2;
            if(trace_on)
                $display("EDGE %0d %b %b %b %b %b",clocks,tms,tdi,tdo,drive,sense);
            tck=1; #2; tck=0; #2;
            clocks=clocks+1;
        end
    endtask

    reg [3:0] got;
    // Enter from Run-Test/Idle and return there after Update.
    // The host shifts each word least-significant bit first.
    task scan(input is_ir,input integer width,input [3:0] word_in,input pause_mid);
        integer i;
        begin
            pulse(1,0);
            if(is_ir) pulse(1,0);
            pulse(0,0); pulse(0,0);
            got=0;
            for(i=0;i<width;i=i+1) begin
                got[i]=tdo;
                if (pause_mid && i==0 && width>1) begin
                    pulse(1,word_in[i]);
                    pulse(0,0); pulse(0,0); pulse(1,0); pulse(0,0);
                end else pulse(i==width-1,word_in[i]);
            end
            pulse(1,0); pulse(0,0);
            if(is_ir && got!==4'b0001) $fatal(1,"Capture-IR");
        end
    endtask

    integer p;
    initial begin
        $dumpfile("build/tap.vcd"); $dumpvars(0,test);
        #1; trst_n=0; #1; tck=0; #1; trst_n=1;
        repeat(5) pulse(1,0);
        pulse(0,0);

        scan(0,3,3'b101,0);
        if(got!==4'b0010) $fatal(1,"Reset BYPASS delay");

        scan(1,2,1,1);
        scan(0,4,1,1);
        if(got!==4'b1010 || drive!==func) $fatal(1,"SAMPLE/PRELOAD");

        scan(1,2,0,0);
        if(drive!==1) $fatal(1,"Preload transfer");

        for(fault=0;fault<=6;fault=fault+1) begin
            for(p=0;p<4;p=p+1) begin
                trace_on=(fault==5 && p==1);
                scan(0,4,p,0);
                if(drive!==p[1:0]) $fatal(1,"Drive update");
                scan(0,4,p,1);
                if(got[1:0]!==p[1:0]) $fatal(1,"Output capture");
                $display("READ %0d %0d %b",fault,p,got[3:2]);
                trace_on=0;
            end
        end

        func=2;
        repeat(5) pulse(1,0);
        if(drive!==func) $fatal(1,"TMS reset did not return pin control");
        pulse(0,0); scan(0,3,3'b101,0);
        if(got!==2) $fatal(1,"TMS reset BYPASS");

        $display("PASS serial protocol");
        $finish;
    end
endmodule
