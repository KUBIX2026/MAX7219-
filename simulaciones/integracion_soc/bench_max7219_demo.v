`timescale 1ns / 100ps
module bench_max7219_demo;
    reg clk = 0, resetn = 0;
    always #18.52 clk = ~clk;
    wire spi_clk, spi_mosi, spi_miso, spi_cs_n;
    wire MAX7219_DIN, MAX7219_CLK, MAX7219_CS;
    SOC #(.UART_CLK_FREQ(27000000)) dut (
        .clk(clk), .resetn(resetn), .RXD(1'b1),
        .nes_data(1'b1), .ps2_clk(1'b1), .ps2_dat(1'b1),
        .spi_clk(spi_clk), .spi_mosi(spi_mosi), .spi_miso(spi_miso), .spi_cs_n(spi_cs_n),
        .MAX7219_DIN(MAX7219_DIN), .MAX7219_CLK(MAX7219_CLK), .MAX7219_CS(MAX7219_CS)
    );
    bench_spi_flash_model flash_model (.CLK(spi_clk), .CS_N(spi_cs_n), .MOSI(spi_mosi), .MISO(spi_miso));
    localparam TOTAL=222;
    reg [63:0] expected [0:TOTAL-1];
    reg [63:0] received=0;
    reg frame_active=0;
    integer bit_count=0, frame_count=0, pass_count=0, fail_count=0;
    integer fd, i, screen;
    integer screen_errors=0;
    function automatic string screen_name(input integer n);
        case(n)
            0: screen_name="PONG 03-02";
            1: screen_name="SNAKE L015 M03";
            2: screen_name="GALAGA";
            3: screen_name="BREAKOUT";
            4: screen_name="ROAD TIME 01:25";
            5: screen_name="ROAD SPEED 120 FUEL 75%";
            6: screen_name="NUMBER 1250";
            7: screen_name="TEXT KUBIX";
            8: screen_name="GOAL";
            9: screen_name="SNAKE_LOSE";
            10: screen_name="HIT";
            11: screen_name="MISS";
            12: screen_name="WIN";
            13: screen_name="GALAGA_LOSE";
            14: screen_name="NEW_WAVE";
            15: screen_name="FINISH";
            16: screen_name="CRASH";
            17: screen_name="TIMEOUT";
            18: screen_name="FUEL";
            19: screen_name="RECORD";
            20: screen_name="TETRIS";
            21: screen_name="LEVEL";
            22: screen_name="LINE";
            23: screen_name="MENU";
            24: screen_name="APPLE";
            25: screen_name="ALIEN";
            default: screen_name="UNKNOWN";
        endcase
    endfunction
    initial begin
        $readmemh("max7219_demo_expected.hex",expected);
        for(i=0;i<TOTAL;i=i+1)
            if (^expected[i] === 1'bx) $fatal(1,"Missing expected frame %0d",i+1);
        fd=$fopen("max7219_demo_received.txt","w");
        if(fd==0) $fatal(1,"Cannot open received frames file");
        if($test$plusargs("vcd")) begin
            $dumpfile("bench_max7219_demo.vcd");
            $dumpvars(1,bench_max7219_demo);
            $dumpvars(1,dut.max7219);
        end
        repeat(100) @(negedge clk);
        resetn=1;
        $display("--- INITIALIZATION ---");
        fork
            begin
                wait(frame_count>=TOTAL);
                repeat(10000) @(negedge clk);
            end
            begin
                repeat(10000000) @(negedge clk);
                $display("TIMEOUT");
            end
        join_any
        disable fork;
        $fclose(fd);
        $display("\nExpected: %0d Received: %0d PASS: %0d FAIL: %0d",TOTAL,frame_count,pass_count,fail_count);
        if(frame_count==TOTAL && pass_count==TOTAL && fail_count==0 && !frame_active) begin
            $display("MAX7219 DEMO: PASS");
            $finish;
        end else $fatal(1,"MAX7219 DEMO: FAIL");
    end
    always @(negedge MAX7219_CS) if(resetn) begin
        received=0; bit_count=0; frame_active=1;
    end
    always @(posedge MAX7219_CLK) if(frame_active && !MAX7219_CS) begin
        received={received[62:0],MAX7219_DIN}; bit_count=bit_count+1;
    end
    always @(posedge MAX7219_CS) if(frame_active) begin
        frame_active=0;
        $fdisplay(fd,"%016h",received);
        if(frame_count>=14 && frame_count<TOTAL && (frame_count-14)%8==0) begin
            screen=(frame_count-14)/8;
            screen_errors=0;
            $display("\n--- SCREEN %0d: %s ---",screen+1,screen_name(screen));
        end
        if(frame_count<TOTAL && bit_count==64 && received===expected[frame_count]) begin
            pass_count=pass_count+1;
            $display("PASS frame %0d: %016h (%0d bits)",frame_count+1,received,bit_count);
        end else begin
            fail_count=fail_count+1; screen_errors=screen_errors+1;
            $display("FAIL frame %0d: %016h (%0d bits)",frame_count+1,received,bit_count);
            if(frame_count<TOTAL) $display("Expected: %016h",expected[frame_count]);
        end
        if(frame_count>=14 && frame_count<TOTAL && (frame_count-14)%8==7)
            $display("SCREEN %0d: %0d/8 PASS",screen+1,8-screen_errors);
        frame_count=frame_count+1;
    end
endmodule
