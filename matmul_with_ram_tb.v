`timescale 1ns/1ns
module matmul_tb;

    reg clk;
    reg resetn;
    reg pe_resetn;
    reg start;

    logic [9:0] PADDR;
    logic [4:0] PWDATA,PRDATA; 
    logic PSEL, PENABLE;
    logic PWRITE;
    logic done ; 
    //DUT
    matrix_multiplication u_matmul(
        .clk(clk), 
        .resetn(resetn), 
        .pe_resetn(pe_resetn), 
        .PWDATA(PWDATA),
	.PRDATA(PRDATA),
	.PADDR(PADDR),
	.PSEL(PSEL),
	.PENABLE(PENABLE),
	.PWRITE(PWRITE)
	);
    
    //Clock Generation  
    initial 
    begin
        clk = 0;
        forever 
        begin
            #10 clk = ~clk;
        end
    end
    
    //Reset
    initial 
    begin
        resetn = 0;
        pe_resetn = 0;
        #55;
        resetn = 1;
        pe_resetn = 1;
    end
    
    //Perform test    
    initial 
    begin
            PSEL = 1;
	    PENABLE = 1 ;
	    PWRITE = 1  ;
	    @(posedge clk)
	    PADDR = 'd0 ;
	    PWDATA = 1'b0;
	    @(posedge clk)	    
	    PWDATA = 'h1;
	    PADDR = 'd2; //address stride a 
	    @(posedge clk)	    
	    PADDR = 'd10; //addr stride b 
	    @(posedge clk)	    
	    PADDR = 'd18; //addr stride c 
	    @(posedge clk)	    
	    PADDR = 'd26;
	    PWDATA = 8'b0; 
	    @(posedge clk)	    
	    PADDR = 'd26; 
	    @(posedge clk)	    
	    PADDR = 'd36 ;
	    @(posedge clk)	    
	    PADDR = 'd46 ;
	    #115 
	    PADDR = 'd0 ; //start
	    PWDATA = 1'b1 ; 
	    #2
	    PWRITE=0;
	    PADDR = 'd1;
	    @(posedge PRDATA)
	    done = PRDATA;
 	     PADDR = 'd0 ; //start
	    PWDATA = 1'b0 ; 
            #1000; 
	   $finish; 
	    
	    /*
        start = 0;
        #115 start = 1;
        @(posedge done);
        start = 0;
        #100;         
        #115 start = 1;
        @(posedge done);
        start = 0;
        #100; 
        $finish;
	#115 start = 1;
        @(posedge done);
        start = 0;
        #1000; */

    end
    

// Sample test case
//  A           B       Output   Output in hex
// 1 1 1 1   1 1 1 1   4 4 4 4    4 4 4 4
// 1 1 1 1   1 1 1 1   4 4 4 4    4 4 4 4
// 1 1 1 1   1 1 1 1   4 4 4 4    4 4 4 4
// 1 1 1 1   1 1 1 1   4 4 4 4    4 4 4 4

//    integer i;
//    
//    initial 
//    begin
//        for (i=0; i<4; i = i + 1) 
//        begin
//            u_matmul.matrix_A.ram[i] = {8'h01, 8'h01, 8'h01, 8'h01};
//            u_matmul.matrix_B.ram[i] = {8'h01, 8'h01, 8'h01, 8'h01};
//        end
//    end
    

//Actual test case
//  A           B        Output       Output in hex
// 8 4 6 8   1 1 3 0   98 90 82 34    62 5A 52 22
// 3 3 3 7   0 1 4 3   75 63 51 26    4B 3F 33 1A
// 5 2 1 6   3 5 3 1   62 48 44 19    3E 30 2C 13
// 9 1 0 5   9 6 3 2   54 40 46 13    36 28 2E 0D


initial begin
   //A is stored in ROW MAJOR format
   //A[0][0] (8'h08) should be the least significant byte of ram[0]
   //The first column of A should be read together. So, it needs to be 
   //placed in the first matrix_A ram location.
   //This is due to Verilog conventions declaring {MSB, ..., LSB}
        u_matmul.matrix_A.ram[3]  = {8'h22, 8'h22, 8'h22, 8'h22}; 
        u_matmul.matrix_A.ram[2]  = {8'h22, 8'h22, 8'h22, 8'h22};
        u_matmul.matrix_A.ram[1]  = {8'h22, 8'h22, 8'h22, 8'h22};
        u_matmul.matrix_A.ram[0]  = {8'h22, 8'h22, 8'h22, 8'h22};

  //B is stored in COL MAJOR format
   //B[0][0] (8'h01) should be the least significant of ram[0]
   //The first row of B should be read together. So, it needs to be 
   //placed in the first matrix_B ram location. 
        u_matmul.matrix_B.ram[3]  = {8'h22, 8'h22, 8'h22, 8'h22};
        u_matmul.matrix_B.ram[2]  = {8'h22, 8'h22, 8'h22, 8'h22};
        u_matmul.matrix_B.ram[1]  = {8'h22, 8'h22, 8'h22, 8'h22};
        u_matmul.matrix_B.ram[0]  = {8'h22, 8'h22, 8'h22, 8'h22};
@(posedge done);
$display("=== Output Matrix C ===");
for (int i = 0; i < 4; i++) begin
  for (int j = 0; j < 4; j++) begin
    $display("C[%0d][%0d] = %0x", i, j, u_matmul.matrix_C.ram[i*4 + j]);
  end
end

end

initial begin
	$fsdbDumpvars;
end

endmodule
