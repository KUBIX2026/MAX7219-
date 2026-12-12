`timescale 1ns/1ps
module peripheral_max7219_TB;
    reg clk=0, reset=1, cs=0, rd=0, wr=0;
    reg [4:0] addr=0;
    reg [31:0] d_in=0;
    wire [31:0] d_out;
    wire SDOUT,SCLK,CS;
    peripheral_max7219 dut(.*);
    always #5 clk=~clk;
    reg [63:0] expected [0:23];
    reg [63:0] captured;
    integer count=0, frames=0, i;
    always @(negedge CS) begin count=0; captured=0; end
    always @(posedge SCLK) if (!CS) begin
        captured={captured[62:0],SDOUT}; count=count+1;
    end
    always @(posedge CS) if (!reset) begin
        if (count != 64 || frames >= 24 || captured !== expected[frames])
            $fatal(1,"FAIL frame %0d bits=%0d data=%h expected=%h",frames,count,captured,expected[frames]);
        $display("PASS frame %0d bits=%0d data=%h",frames,count,captured);
        frames=frames+1;
    end
    task write_reg(input [4:0] a,input [31:0] v);
        begin @(negedge clk); cs=1; wr=1; addr=a; d_in=v;
        @(negedge clk); cs=0; wr=0; end
    endtask
    task check_status(input [2:0] s);
        begin @(negedge clk); cs=1; rd=1; addr=12; #1;
        if(d_out !== {29'b0,s}) $fatal(1,"STATUS expected %b got %h",s,d_out);
        @(negedge clk); cs=0; rd=0; end
    endtask
    task wait_ready;
        begin @(negedge clk); cs=1; rd=1; addr=12; #1;
        while(d_out[0] !== 1'b0) begin @(negedge clk); #1; end
        @(negedge clk); cs=0; rd=0; end
    endtask
    task send_frame(input [63:0] f);
        begin wait_ready; write_reg(0,f[31:0]); write_reg(4,f[63:32]); write_reg(8,1); wait_ready; end
    endtask
    initial begin
        expected[0]={4{16'h0c00}}; expected[1]={4{16'h0f00}};
        expected[2]={4{16'h0900}}; expected[3]={4{16'h0b07}};
        expected[4]={4{16'h0a04}};
        for(i=1;i<=8;i=i+1) expected[i+4]={4{16'h0000}} | (64'h0100010001000100*i);
        expected[13]={4{16'h0c01}};
        expected[14]=64'h01aa01550181017e;
        expected[15]=64'h02ff020002180224;
        // Eight arbitrary rows: different bytes for each of four chips.
        for(i=0;i<8;i=i+1) expected[16+i]=64'h0081004200240018 | (64'h0100010001000100*(i+1));
        $dumpfile("peripheral_max7219_TB.vcd"); $dumpvars(0,peripheral_max7219_TB);
        repeat(4) @(negedge clk); reset=0;
        check_status(3'b001); write_reg(8,1); // ignored during init
        wait_ready; check_status(3'b010);
        if(frames!=14) $fatal(1,"init frames=%0d",frames);
        write_reg(0,expected[14][31:0]); write_reg(4,expected[14][63:32]); write_reg(8,1);
        check_status(3'b011);
        write_reg(0,expected[15][31:0]); write_reg(4,expected[15][63:32]); write_reg(8,1); // ignored while busy
        wait_ready; check_status(3'b110);
        if(frames!=15) $fatal(1,"unexpected frames=%0d",frames);
        write_reg(8,1); wait_ready; check_status(3'b110);
        for(i=16;i<24;i=i+1) send_frame(expected[i]);
        repeat(100) @(negedge clk);
        if(frames!=24) $fatal(1,"total frames=%0d",frames);
        $display("PASS all 24 frames (1536 bits): init, MMIO, full image"); $finish;
    end
    initial begin #1000000; $fatal(1,"timeout"); end
endmodule
