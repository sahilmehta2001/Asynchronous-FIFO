`timescale 1ns/1ps

module tb_fifo1();
    // Parameters
    parameter DSIZE = 8;
    parameter ASIZE = 5;
    parameter DEPTH = 1 << ASIZE;  // 16 entries
    
    // Clock and reset signals
    reg wclk, rclk;
    reg wrst_n, rrst_n;
    
    // FIFO signals
    reg [DSIZE-1:0] wdata;
    reg winc, rinc;
    wire [DSIZE-1:0] rdata;
    wire wfull, rempty;
    
    // Test control
    integer i;
    reg [DSIZE-1:0] expected_data;
    
    // Instantiate FIFO
    fifo1 #(
        .DSIZE(DSIZE),
        .ASIZE(ASIZE)
    ) uut (
        .rdata(rdata),
        .wfull(wfull),
        .rempty(rempty),
        .wdata(wdata),
        .winc(winc),
        .wclk(wclk),
        .wrst_n(wrst_n),
        .rinc(rinc),
        .rclk(rclk),
        .rrst_n(rrst_n)
    );
    
    // Clock generation - Different frequencies for realistic async testing
    initial begin
        wclk = 0;
        forever #5 wclk = ~wclk;  // 100MHz write clock (10ns period)
    end
    
    initial begin
        rclk = 0;
        forever #10 rclk = ~rclk;  // 50MHz read clock (20ns period)
    end
    
    // Reset task
    task reset_fifo;
        begin
            wrst_n = 0;
            rrst_n = 0;
            winc = 0;
            rinc = 0;
            wdata = 0;
            #50;
            wrst_n = 1;
            rrst_n = 1;
            #20;
        end
    endtask
    
    // Write data task
    task write_data(input [DSIZE-1:0] data);
        begin
            @(posedge wclk);
            wdata = data;
            winc = 1;
            @(posedge wclk);
            winc = 0;
        end
    endtask
    
    // Read data task
    task read_data;
        begin
            @(posedge rclk);
            rinc = 1;
            @(posedge rclk);
            rinc = 0;
        end
    endtask
    
    // Main test sequence
    initial begin
        $display("=== Starting FIFO Testbench ===");
        
        // Initialize
        reset_fifo();
        
        // Test 1: Check initial conditions
        $display("\n--- Test 1: Initial Conditions ---");
        if (rempty && !wfull) begin
            $display("PASS: Initial state - empty=1, full=0");
        end else begin
            $display("FAIL: Initial state incorrect");
        end
        
        // Test 2: Single write/read
        $display("\n--- Test 2: Single Write/Read ---");
        write_data(8'hAA);
        #20;
        if (!rempty) begin
            $display("PASS: FIFO not empty after write");
        end else begin
            $display("FAIL: FIFO still empty after write");
        end
        
        read_data();
        #20;
        if (rdata == 8'hAA) begin
            $display("PASS: Read correct data: 0x%h", rdata);
        end else begin
            $display("FAIL: Read incorrect data: 0x%h, expected: 0xAA", rdata);
        end
        
        // Test 3: Fill FIFO to full
        $display("\n--- Test 3: Fill FIFO to Full ---");
        for (i = 0; i < DEPTH; i = i + 1) begin
            write_data(i);
            #10;
        end
        
        if (wfull) begin
            $display("PASS: FIFO full after %d writes", DEPTH);
        end else begin
            $display("FAIL: FIFO not full after %d writes", DEPTH);
        end
        
        // Test 4: Try to write when full
        $display("\n--- Test 4: Write When Full ---");
        write_data(8'hFF);
        #20;
        if (wfull) begin
            $display("PASS: FIFO remains full, no overflow");
        end else begin
            $display("FAIL: FIFO overflow occurred");
        end
        
        // Test 5: Empty FIFO completely
        $display("\n--- Test 5: Empty FIFO Completely ---");
        for (i = 0; i < DEPTH; i = i + 1) begin
            expected_data = i;
            read_data();
            #20;
            if (rdata == expected_data) begin
                $display("Read %d: PASS - Data=0x%h", i, rdata);
            end else begin
                $display("Read %d: FAIL - Data=0x%h, Expected=0x%h", i, rdata, expected_data);
            end
        end
        
        if (rempty) begin
            $display("PASS: FIFO empty after %d reads", DEPTH);
        end else begin
            $display("FAIL: FIFO not empty after %d reads", DEPTH);
        end
        
        // Test 6: Try to read when empty
        $display("\n--- Test 6: Read When Empty ---");
        read_data();
        #20;
        if (rempty) begin
            $display("PASS: FIFO remains empty, no underflow");
        end else begin
            $display("FAIL: FIFO underflow occurred");
        end
        
        // Test 7: Simultaneous read/write
        $display("\n--- Test 7: Simultaneous Read/Write ---");
        reset_fifo();
        
        // Fill half the FIFO
        for (i = 0; i < DEPTH/2; i = i + 1) begin
            write_data(i + 8'h10);
        end
        
        // Simultaneous read and write
        fork
            begin
                for (i = 0; i < 8; i = i + 1) begin
                    write_data(i + 8'h50);
                    #20;
                end
            end
            begin
                #10;  // Small delay
                for (i = 0; i < 8; i = i + 1) begin
                    read_data();
                    #20;
                end
            end
        join
        
        $display("PASS: Simultaneous read/write completed");
        
        // Test 8: Different clock speeds (more realistic async test)
        $display("\n--- Test 8: Different Clock Frequencies ---");
        reset_fifo();
        
        // Write faster than read - should eventually fill
        fork
            begin
                for (i = 0; i < 20; i = i + 1) begin
                    if (!wfull) write_data(i + 8'h80);
                    #10;  // Fast write rate
                end
            end
            begin
                #50;  // Start reading after some writes
                for (i = 0; i < 15; i = i + 1) begin
                    if (!rempty) read_data();
                    #30;  // Slower read rate
                end
            end
        join
        
        $display("PASS: Different clock frequency test completed");
        
        // Test 9: Read faster than write - should eventually empty
        $display("\n--- Test 9: Read Faster Than Write ---");
        reset_fifo();
        
        // Fill some initial data
        for (i = 0; i < 8; i = i + 1) begin
            write_data(i + 8'h90);
        end
        
        fork
            begin
                for (i = 0; i < 10; i = i + 1) begin
                    if (!wfull) write_data(i + 8'hC0);
                    #40;  // Slow write rate
                end
            end
            begin
                #20;
                for (i = 0; i < 15; i = i + 1) begin
                    if (!rempty) read_data();
                    #15;  // Fast read rate
                end
            end
        join
        
        $display("PASS: Read faster than write test completed");
        
        // Test 10: Reset during operation
        $display("\n--- Test 10: Reset During Operation ---");
        // Fill some data
        for (i = 0; i < 5; i = i + 1) begin
            write_data(i + 8'hA0);
        end
        
        // Reset
        wrst_n = 0;
        rrst_n = 0;
        #30;
        wrst_n = 1;
        rrst_n = 1;
        #20;
        
        if (rempty && !wfull) begin
            $display("PASS: Reset clears FIFO properly");
        end else begin
            $display("FAIL: Reset didn't clear FIFO");
        end
        
        // Test 11: Corner case - wrap around (CORRECTED VERSION)
        $display("\n--- Test 11: Wrap Around Test ---");
        reset_fifo();
        
        // Fill completely
        for (i = 0; i < DEPTH; i = i + 1) begin
            write_data(i);
        end
        #20; // Wait for wfull to stabilize
        $display("Step 1: Filled FIFO completely, wfull=%b", wfull);
        
        // Read half
        for (i = 0; i < DEPTH/2; i = i + 1) begin
            read_data();
            #20; // Wait for read to complete
        end
        $display("Step 2: Read half entries, wfull=%b rempty=%b", wfull, rempty);
        
        // Write half again (this should wrap around the write pointer)
        for (i = 0; i < DEPTH/2; i = i + 1) begin
            write_data(i + 8'hB0);
        end
        #20; // Wait for wfull to stabilize after all writes
        $display("Step 3: Wrote half entries again, wfull=%b", wfull);
        
        // Now FIFO should be full again due to wrap around
        if (wfull && !rempty) begin
            $display("PASS: Wrap around works correctly - FIFO full again");
        end else begin
            $display("FAIL: Wrap around failed - wfull=%b rempty=%b", wfull, rempty);
        end
        
        // Verify data integrity across wrap boundary
        $display("Step 4: Verifying data integrity across wrap boundary");
        
        // Read remaining original data (second half: 8-15)
        // These should be the original values that weren't read yet
        for (i = DEPTH/2; i < DEPTH; i = i + 1) begin
            expected_data = i; // Original data values
            read_data();
            #20;
            if (rdata == expected_data) begin
                $display("Original data %d: PASS - 0x%h", i, rdata);
            end else begin
                $display("Original data %d: FAIL - got 0x%h, expected 0x%h", i, rdata, expected_data);
            end
        end
        
        // Read wrapped data (0xB0-0xB7)
        // These are the new values written after the wrap
        for (i = 0; i < DEPTH/2; i = i + 1) begin
            expected_data = i + 8'hB0;
            read_data();
            #20;
            if (rdata == expected_data) begin
                $display("Wrapped data %d: PASS - 0x%h", i, rdata);
            end else begin
                $display("Wrapped data %d: FAIL - got 0x%h, expected 0x%h", i, rdata, expected_data);
            end
        end
        
        // Verify FIFO is empty
        if (rempty) begin
            $display("PASS: FIFO empty after wrap-around test");
        end else begin
            $display("FAIL: FIFO not empty after wrap-around test");
        end
        
        // Test 12: Additional wrap-around validation
        $display("\n--- Test 12: Multiple Wrap-Around Cycles ---");
        reset_fifo();
        
        // Test multiple wrap-around cycles
        for (i = 0; i < 3; i = i + 1) begin
            $display("Wrap cycle %d:", i);
            
            // Fill completely
            for (expected_data = 0; expected_data < DEPTH; expected_data = expected_data + 1) begin
                write_data(expected_data + (i * 8'h20));
            end
            #20;
            
            // Read completely
            for (expected_data = 0; expected_data < DEPTH; expected_data = expected_data + 1) begin
                read_data();
                #20;
                if (rdata == (expected_data + (i * 8'h20))) begin
                    $display("  Cycle %d, Data %d: PASS - 0x%h", i, expected_data, rdata);
                end else begin
                    $display("  Cycle %d, Data %d: FAIL - got 0x%h, expected 0x%h", 
                            i, expected_data, rdata, expected_data + (i * 8'h20));
                end
            end
        end
        
        $display("PASS: Multiple wrap-around cycles completed");
        
        // Test 13: Gray code pointer validation
        $display("\n--- Test 13: Gray Code Pointer Validation ---");
        reset_fifo();
        
        // This test validates that gray code pointers work correctly
        // by doing partial fills and reads
        for (i = 1; i <= DEPTH; i = i + 1) begin
            // Write i entries
            for (expected_data = 0; expected_data < i; expected_data = expected_data + 1) begin
                write_data(expected_data + 8'hD0);
            end
            #20;
            
            // Read i entries
            for (expected_data = 0; expected_data < i; expected_data = expected_data + 1) begin
                read_data();
                #20;
                if (rdata == (expected_data + 8'hD0)) begin
                    $display("Gray test %d-%d: PASS - 0x%h", i, expected_data, rdata);
                end else begin
                    $display("Gray test %d-%d: FAIL - got 0x%h, expected 0x%h", 
                            i, expected_data, rdata, expected_data + 8'hD0);
                end
            end
            
            // Verify empty
            if (!rempty) begin
                $display("FAIL: FIFO should be empty after gray test %d", i);
            end
        end
        
        $display("PASS: Gray code pointer validation completed");
        
        $display("\n=== All Tests Completed ===");
        #100;
        $finish;
    end
    
    // Monitor for debugging
    initial begin
        $monitor("Time=%0t | wfull=%b rempty=%b | wdata=0x%h rdata=0x%h | winc=%b rinc=%b", 
                 $time, wfull, rempty, wdata, rdata, winc, rinc);
    end
    
    // Waveform dump
    initial begin
        $dumpfile("fifo_test.vcd");
        $dumpvars(0, tb_fifo1);
    end
    
endmodule