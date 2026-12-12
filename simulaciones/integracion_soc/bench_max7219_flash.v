`timescale 1ns / 100ps

module bench_max7219_flash;

    // Reloj y reset
    reg clk = 1'b0;
    reg resetn = 1'b0;

    always #18.52 clk = ~clk;

    // SPI Flash
    wire spi_clk;
    wire spi_mosi;
    wire spi_miso;
    wire spi_cs_n;

    // MAX7219
    wire MAX7219_DIN;
    wire MAX7219_CLK;
    wire MAX7219_CS;

    // Sistema completo KUBIX
    SOC #(
        .UART_CLK_FREQ(27000000)
    ) dut (
        .clk(clk),
        .resetn(resetn),
        .RXD(1'b1),
        .nes_data(1'b1),
        .ps2_clk(1'b1),
        .ps2_dat(1'b1),

        .spi_clk(spi_clk),
        .spi_mosi(spi_mosi),
        .spi_miso(spi_miso),
        .spi_cs_n(spi_cs_n),

        .MAX7219_DIN(MAX7219_DIN),
        .MAX7219_CLK(MAX7219_CLK),
        .MAX7219_CS(MAX7219_CS)
    );

    // Modelo original de SPI Flash
    bench_spi_flash_model flash_model (
        .CLK(spi_clk),
        .CS_N(spi_cs_n),
        .MOSI(spi_mosi),
        .MISO(spi_miso)
    );

    // Monitor SPI
    reg [63:0] received = 64'b0;

    integer bit_count = 0;
    integer frame_count = 0;
    integer pass_count = 0;
    integer fail_count = 0;

    reg frame_active = 1'b0;

    reg [63:0] expected [0:21];

    initial begin

        // Inicializacion desde Verilog
        expected[0]  = 64'h0C000C000C000C00;
        expected[1]  = 64'h0F000F000F000F00;
        expected[2]  = 64'h0900090009000900;
        expected[3]  = 64'h0B070B070B070B07;
        expected[4]  = 64'h0A040A040A040A04;

        expected[5]  = 64'h0100010001000100;
        expected[6]  = 64'h0200020002000200;
        expected[7]  = 64'h0300030003000300;
        expected[8]  = 64'h0400040004000400;
        expected[9]  = 64'h0500050005000500;
        expected[10] = 64'h0600060006000600;
        expected[11] = 64'h0700070007000700;
        expected[12] = 64'h0800080008000800;

        expected[13] = 64'h0C010C010C010C01;

        // Imagen enviada desde C
        expected[14] = 64'h01AA01AA01AA01AA;
        expected[15] = 64'h0255025502550255;
        expected[16] = 64'h03AA03AA03AA03AA;
        expected[17] = 64'h0455045504550455;
        expected[18] = 64'h05AA05AA05AA05AA;
        expected[19] = 64'h0655065506550655;
        expected[20] = 64'h07AA07AA07AA07AA;
        expected[21] = 64'h0855085508550855;

    end

    // Inicio de trama
    always @(negedge MAX7219_CS) begin
        if (resetn) begin
            received = 64'b0;
            bit_count = 0;
            frame_active = 1'b1;
        end
    end

    // Captura de datos MSB first
    always @(posedge MAX7219_CLK) begin
        if (frame_active && !MAX7219_CS) begin

            received = {
                received[62:0],
                MAX7219_DIN
            };

            bit_count = bit_count + 1;

        end
    end

    // Verificacion de trama
    always @(posedge MAX7219_CS) begin

        if (frame_active) begin

            frame_active = 1'b0;

            if (frame_count == 14)
                $display(
                    "\n--- TRANSMISIONES DESDE C ---"
                );

            if (
                frame_count < 22 &&
                bit_count == 64 &&
                received === expected[frame_count]
            ) begin

                pass_count = pass_count + 1;

                $display(
                    "PASS frame %0d: %016h (%0d bits)",
                    frame_count + 1,
                    received,
                    bit_count
                );

            end else begin

                fail_count = fail_count + 1;

                $display(
                    "FAIL frame %0d: %016h (%0d bits)",
                    frame_count + 1,
                    received,
                    bit_count
                );

                if (frame_count < 22)
                    $display(
                        "Esperado: %016h",
                        expected[frame_count]
                    );

            end

            frame_count = frame_count + 1;

        end

    end

    // Secuencia principal
    initial begin

        $dumpfile("bench_max7219_flash.vcd");

        $dumpvars(1, bench_max7219_flash);
        $dumpvars(1, dut);
        $dumpvars(1, dut.max7219);

        repeat (100) @(negedge clk);

        resetn = 1'b1;

        $display(
            "--- INICIALIZACION DESDE VERILOG ---"
        );

        fork

            begin
                wait (frame_count >= 22);
                repeat (1000) @(posedge clk);
            end

            begin
                repeat (3_000_000) @(posedge clk);
                $display("TIMEOUT DE SIMULACION");
            end

        join_any

        disable fork;

        $display("\n========== RESUMEN ==========");
        $display("Tramas esperadas : 22");
        $display("Tramas recibidas : %0d", frame_count);
        $display("PASS             : %0d", pass_count);
        $display("FAIL             : %0d", fail_count);

        if (
            frame_count == 22 &&
            pass_count == 22 &&
            fail_count == 0
        ) begin

            $display("INTEGRACION MAX7219: PASS");
            $finish;

        end else begin

            $fatal(1, "INTEGRACION MAX7219: FAIL");

        end

    end

endmodule
