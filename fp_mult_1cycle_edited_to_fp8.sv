`timescale 1ns / 1ps

//////////////////////////////////////////////////////////////////////////////////
//
// Create Date:    08:40:21 09/19/2012 
// Module Name:    FPMult
// Project Name: 	 Floating Point Project
// Author:			 Fredrik Brosser
//
//////////////////////////////////////////////////////////////////////////////////

module FPMult_1cycle(
		clk,
		rst,
		a,
		b,
		result,
		flags
    );
	
	// Input Ports
	input clk ;							// Clock
	input rst ;							// Reset signal
	input [7:0] a;					// Input A, a 32-bit floating point number
	input [7:0] b;					// Input B, a 32-bit floating point number
	
	// Output ports
	output [7:0] result ;					// Product, result of the operation, 32-bit FP number
	output [4:0] flags ;				// Flags indicating exceptions according to IEEE754
	
	// Internal signals
	wire [31:0] Z_int ;				// Product, result of the operation, 32-bit FP number
	wire [4:0] Flags_int ;			// Flags indicating exceptions according to IEEE754
	
	wire Sa ;							// A's sign
	wire Sb ;							// B's sign
	wire Sp ;							// Product sign
	wire [7:0] Ea ;					// A's exponent
	wire [7:0] Eb ;					// B's exponent
	wire [8:0] Ep ;					// Product exponent
	wire [47:0] Mp ;					// Product mantissa
	wire [4:0] InputExc ;			// Exceptions in inputs
	wire [22:0] NormM ;				// Normalized mantissa
	wire [8:0] NormE ;				// Normalized exponent
	wire [23:0] RoundM ;				// Normalized mantissa
	wire [8:0] RoundE ;				// Normalized exponent
	wire [23:0] RoundMP ;				// Normalized mantissa
	wire [8:0] RoundEP ;				// Normalized exponent
	wire GRS ;

	reg [63:0] pipe_0;			// Pipeline register Input->Prep
	reg [92:0] pipe_1;			// Pipeline register Prep->Execute
	reg [38:0] pipe_2;			// Pipeline register Execute->Normalize
	reg [72:0] pipe_3;			// Pipeline register Normalize->Round
	reg [36:0] pipe_4;			// Pipeline register Round->Output
	
	wire input_zero;
	assign result = input_zero? 8'b00000000: Z_int[7:0] ;
	assign flags = Flags_int[4:0] ;
        
	assign input_zero = (a==8'b0 || b==8'b0);	
	// Prepare the operands for alignment and check for exceptions
	//FPMult_PrepModule PrepModule(clk, rst, pipe_0[63:32], pipe_0[31:0], Sa, Sb, Ea[7:0], Eb[7:0], Mp[47:0], InputExc[4:0]) ;
	FPMult_PrepModule PrepModule(clk, rst, a[7:0], b[7:0], 
		//outputs 
		Sa, Sb, Ea[2:0], Eb[2:0], Mp[15:0], InputExc[4:0]) ;
	
	// Perform (unsigned) mantissa multiplication
	//FPMult_ExecuteModule ExecuteModule(pipe_1[92:70], pipe_1[69:53], pipe_1[52:5], pipe_1[68:61], pipe_1[60:53], pipe_1[70], pipe_1[69], Sp, NormE[8:0], NormM[22:0], GRS) ;
	FPMult_ExecuteModule ExecuteModule(pipe_1[92:70], pipe_1[69:53], Mp[15:0],Ea[2:0],Eb[2:0],Sa,Sb,
		//outputs       
		Sp, NormE[2:0], NormM[4:0], GRS) ;


	// Round result and if necessary, perform a second (post-rounding) normalization step
//	FPMult_NormalizeModule NormalizeModule(pipe_2[22:0], pipe_2[31:23], RoundE[8:0], RoundEP[8:0], RoundM[23:0], RoundMP[23:0]) ;		
	FPMult_NormalizeModule NormalizeModule(NormM[4:0], NormE[2:0], 
		//outputs 
		RoundE[3:0], RoundEP[3:0], RoundM[4:0], RoundMP[4:0]) ;		


	// Round result and if necessary, perform a second (post-rounding) normalization step
//	FPMult_RoundModule RoundModule(pipe_3[47:24], pipe_3[23:0], pipe_3[65:57], pipe_3[56:48], pipe_3[66], pipe_3[67], pipe_3[72:68], Z_int[31:0], Flags_int[4:0]) ;		
	FPMult_RoundModule RoundModule(RoundM[4:0], RoundMP[4:0], RoundE[3:0], RoundEP[3:0], Sp, GRS, InputExc[4:0], Z_int[7:0], Flags_int[4:0]) ;		


	always @ ( *) begin	
		if(rst) begin
			pipe_0 = 0;
			pipe_1 = 0;
			pipe_2 = 0; 
			pipe_3 = 0;
			pipe_4 = 0;
		end 
		else begin		
			/* PIPE 0
				[63:32] A
				[31:0] B
			*/
			pipe_0 = {a, b} ;
			/* PIPE 1
			        
				[86:71] B[15:0]
				[70] Sa
				[69] Sb
				[68:61] Ea
				[60:53] Eb
				[52:5] Mp
				[4:0] InputExc
			*/
			pipe_1 = {pipe_0[54:32], pipe_0[16:0], Sa, Sb, Ea[7:0], Eb[7:0], Mp[47:0], InputExc[4:0]} ;
			/* PIPE 2
				[38:34] InputExc
				[33] GRS
				[32] Sp
				[31:23] NormE
				[22:0] NormM
			*/
			pipe_2 = {pipe_1[4:0], GRS, Sp, NormE[8:0], NormM[22:0]} ;
			/* PIPE 3
				[72:68] InputExc
				[67] GRS
				[66] Sp	
				[65:57] RoundE
				[56:48] RoundEP
				[47:24] RoundM
				[23:0] RoundMP
			*/
			pipe_3 = {pipe_2[38:32], RoundE[8:0], RoundEP[8:0], RoundM[23:0], RoundMP[23:0]} ;
			/* PIPE 4
				[36:5] Z
				[4:0] Flags
			*/				
			pipe_4 = {Z_int[31:0], Flags_int[4:0]} ;
		end
	end
		
endmodule


module FPMult_ESExecuteModule(
		Ea,
		Eb,
		Sa,
		Sb,
		Ep,
		Sp
    );

	// Input Ports
	input [7:0] Ea ;						// A's exponent
	input [7:0] Eb ;						// B's exponent
	input Sa ;								// A's sign
	input Sb ;								// B's sign
	
	// Output ports
	output [8:0] Ep ;						// The product exponent
	output Sp ;								// Product sign
	
	assign Ep = (Ea + Eb - 127) ;		// Adding the exponents (adjusting for double bias)
	
	assign Sp = (Sa ^ Sb) ;				// Equal signs give a positive product

endmodule


module FPMult_ExceptionModule(
			RoundM,
			RoundE,
			Sgn,
			P
    );

	// Input ports
	input [22:0] RoundM ;							// Rounded mantissa
	input [8:0] RoundE ;								// Rounded exponent
	input Sgn ;											// Final sign
	
	// Output ports
	output [31:0] P ;									// The product
	
	// Add error checking here
	
	assign P = {Sgn, RoundE[7:0], RoundM} ;   // Putting the pieces together
	
endmodule

module FPMult_ExecuteModule(
		a,
		b,
		MpC,
		Ea,
		Eb,
		Sa,
		Sb,
		Sp,
		NormE,
		NormM,
		GRS
    );

	// Input ports
	input [7:0] a ;
	input [7:0] b ;
	input [15:0] MpC ;
	input [2:0] Ea ;						// A's exponent
	input [2:0] Eb ;						// B's exponent
	input Sa ;								// A's sign
	input Sb ;								// B's sign
	
	// Output ports
	output Sp ;								// Product sign
	output [3:0] NormE ;													// Normalized exponent
	output [3:0] NormM ;												// Normalized mantissa
	output GRS ;
	
	wire [47:0] Mp ;
	
	assign Sp = (Sa ^ Sb) ;												// Equal signs give a positive product

//	
//	assign Mp = (MpC<<17) + ({7'b0000001, a[22:0]}*{1'b0, b[16:0]}) ;
	assign Mp = (MpC);	
	assign NormM = (Mp[8] ? Mp[7:4] : Mp[3:0]); // Check for overflow
	assign NormE = (Ea + Eb + Mp[8]);								// If so, increment exponent
	
	assign GRS = ((Mp[4]&(Mp[5]))|(|Mp[3:0])) ;
	
endmodule

module FPMult_NormalizeModule(
		NormM,
		NormE,
		RoundE,
		RoundEP,
		RoundM,
		RoundMP
    );

	// Input Ports
	input [3:0] NormM ;									// Normalized mantissa
	input [3:0] NormE ;									// Normalized exponent

	// Output Ports
	output [3:0] RoundE ;
	output [3:0] RoundEP ;
	output [4:0] RoundM ;
	output [4:0] RoundMP ; 
	
	assign RoundE = NormE - 3 ;
	assign RoundEP = NormE - 2 ;
	assign RoundM = NormM ;
	assign RoundMP = NormM + 1 ;

endmodule

module FPMult_PrepModule (
		clk,
		rst,
		a,
		b,
		Sa,
		Sb,
		Ea,
		Eb,
		Mp,
		InputExc
	);
	
	// Input ports
	input clk ;
	input rst ;
	input [7:0] a ;								// Input A, a 32-bit floating point number
	input [7:0] b ;								// Input B, a 32-bit floating point number
	
	// Output ports
	output Sa ;										// A's sign
	output Sb ;										// B's sign
	output [2:0] Ea ;								// A's exponent
	output [2:0] Eb ;								// B's exponent
	output [15:0] Mp ;							// Mantissa product
	output [4:0] InputExc ;						// Input numbers are exceptions
	
	// Internal signals							// If signal is high...
	wire ANaN ;										// A is a signalling NaN
	wire BNaN ;										// B is a signalling NaN
	wire AInf ;										// A is infinity
	wire BInf ;										// B is infinity
	
	
	assign ANaN = &(a[6:4]) & |(a[3:0]) ;			// All one exponent and not all zero mantissa - NaN
	assign BNaN = &(b[6:4]) & |(b[3:0]);			// All one exponent and not all zero mantissa - NaN
	assign AInf = &(a[6:4]) & ~|(a[3:0]) ;		// All one exponent and all zero mantissa - Infinity
	assign BInf = &(b[6:4]) & ~|(b[3:0]) ;		// All one exponent and all zero mantissa - Infinity
	
	// Check for any exceptions and put all flags into exception vector
	assign InputExc = {(ANaN | BNaN | AInf | BInf), ANaN, BNaN, AInf, BInf} ;
	//assign InputExc = {(ANaN | ANaN | BNaN |BNaN), ANaN, ANaN, BNaN,BNaN} ;
	
	// Take input numbers apart
	assign Sa = a[7] ;							// A's sign
	assign Sb = b[7] ;							// B's sign
	assign Ea = (a[6:4]);						// Store A's exponent in Ea, unless A is an exception
	assign Eb = (b[6:4]);						// Store B's exponent in Eb, unless B is an exception	
	
	assign Mp = ({4'b0000, a[3:0]}*{4'b0000, b[3:0]}) ;

endmodule

module FPMult_RoundModule(
		RoundM,
		RoundMP,
		RoundE,
		RoundEP,
		Sp,
		GRS,
		InputExc,
		Z,
		Flags
    );

	// Input Ports
	input [4:0] RoundM ;									// Normalized mantissa
	input [4:0] RoundMP ;									// Normalized exponent
	input [3:0] RoundE ;									// Normalized mantissa + 1
	input [3:0] RoundEP ;									// Normalized exponent + 1
	input Sp ;												// Product sign
	input GRS ;
	input [4:0] InputExc ;
	
	// Output Ports
	output [7:0] Z ;										// Final product
	output [4:0] Flags ;
	
	// Internal Signals
	wire [8:0] FinalE ;									// Rounded exponent
	wire [23:0] FinalM;
	wire [23:0] PreShiftM;
	
	assign PreShiftM = GRS ? RoundMP : RoundM ;	// Round up if R and (G or S)
	
	// Post rounding normalization (potential one bit shift> use shifted mantissa if there is overflow)
	assign FinalM = (PreShiftM[4] ? {1'b0, PreShiftM[4:1]} : PreShiftM[4:0]) ;
	
	assign FinalE = (PreShiftM[4] ? RoundEP : RoundE) ; // Increment exponent if a shift was done
	
	assign Z = {Sp, FinalE[2:0], FinalM[3:0]} ;   // Putting the pieces together
	assign Flags = InputExc[4:0];

endmodule
