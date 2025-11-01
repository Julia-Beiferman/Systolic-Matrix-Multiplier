`timescale 1ns / 1ps

//////////////////////////////////////////////////////////////////////////////////
//
// Create Date:    01:56:20 09/07/2012 
// Module Name:    FPAddSub
// Project Name: 	 Floating Point Project
// Author:			 Fredrik Brosser
//
// Description:	 Top Module for a 32-bit floating point adder/subtractor.
//						 Follows the IEEE754 Single Precision standard.
//						 Supports only the default rounding mode.
//
//	Inputs:
//				a (32 bits)			: Single precision IEEE754 floating point number
//				b (32 bits)			: Single precision IEEE754 floating point number
//				operation (1 bit)	: Single control bit. 0/Addition, 1/Subtraction
//
//
// Outputs:
//				result (32 bits)	: Result of the operation, in IEEE754 Single format
//				flags	 (5 bits)	: Flags indicating exceptions:
//											Bit 4: Overflow
//											Bit 3: Underflow
//											Bit 2: Divide by Zero
//											Bit 1: Invalid/NaN
//											Bit 0: Inexact
//
//////////////////////////////////////////////////////////////////////////////////

module FP8_AddSub_1cycle(
		clk,
		rst,
		a,
		b,
		operation,
		result_out,
		flags
	);
	
	// Clock and reset
	input clk ;										// Clock signal
	input rst ;										// Reset (active high, resets pipeline registers)
	
	// Input ports
	input [7:0] a ;								// Input A, a 32-bit floating point number
	input [7:0] b ;								// Input B, a 32-bit floating point number
	input operation ;								// Operation select signal
	
	// Output ports
	output [7:0] result_out ;						// Result of the operation
	output [4:0] flags ;							// Flags indicating exceptions according to IEEE754
	
	// Pipeline Registers
	reg [79:0] pipe_1;							// Pipeline register PreAlign->Align1
	reg [67:0] pipe_2;							// Pipeline register Align1->Align3
	reg [76:0] pipe_3;							// Pipeline register Align1->Align3
	reg [69:0] pipe_4;							// Pipeline register Align3->Execute
	reg [51:0] pipe_5;							// Pipeline register Execute->Normalize
	reg [56:0] pipe_6;							// Pipeline register Nomalize->NormalizeShift1
	reg [56:0] pipe_7;							// Pipeline register NormalizeShift2->NormalizeShift3
	reg [54:0] pipe_8;							// Pipeline register NormalizeShift3->Round
	reg [40:0] pipe_9;							// Pipeline register NormalizeShift3->Round
	
	// Internal logics between modules
	logic [6:0] Aout_0 ;							// A - sign
	logic [6:0] Bout_0 ;							// B - sign
	logic Opout_0 ;									// A's sign
	logic Sa_0 ;										// A's sign
	logic Sb_0 ;										// B's sign
	logic MaxAB_1 ;									// Indicates the larger of A and B(0/A, 1/B)
	logic [2:0] CExp_1 ;							// Common Exponent
	logic [4:0] Shift_1 ;							// Number of steps to smaller mantissa shift right (align)
	logic [4:0] Mmax_1 ;							// Larger mantissa
	logic [4:0] InputExc_0 ;						// Input numbers are exceptions
	logic [9:0] ShiftDet_0 ;
	logic [4:0] MminS_1 ;						// Smaller mantissa after 0/16 shift
	logic [5:0] MminS_2 ;						// Smaller mantissa after 0/4/8/12 shift
	logic [5:0] Mmin_3 ;							// Smaller mantissa after 0/1/2/3 shift
	logic [8:0] Sum_4 ;
	logic PSgn_4 ;
	logic Opr_4 ;
	logic [4:0] Shift_5 ;							// Number of steps to shift sum left (normalize)
	logic [32:0] SumS_5 ;							// Sum after 0/16 shift
	logic [32:0] SumS_6 ;							// Sum after 0/16 shift
	logic [32:0] SumS_7 ;							// Sum after 0/16 shift
	logic [22:0] NormM_8 ;						// Normalized mantissa
	logic [8:0] NormE_8;							// Adjusted exponent
	logic ZeroSum_8 ;								// Zero flag
	logic NegE_8 ;									// Flag indicating negative exponent
	logic R_8 ;										// Round bit
	logic S_8 ;										// Final sticky bit
	logic FG_8 ;										// Final sticky bit
	logic [31:0] P_int ;
	logic EOF ;
	logic [6:0] aout_1;
	logic [6:0] bout_1;
	logic [5:0] shiftdet_1;

	logic inputs_zero; 

	assign inputs_zero = (a==7'b0 && b==7'b0);
	logic [7:0] result_out , result; 

	assign result_out = inputs_zero? 8'b00000000:(a==7'b0)? b: (b==7'b0)?a:result;
	// Prepare the operands for alignment and check for exceptions
	FPAddSub_PrealignModule PrealignModule
	(	// Inputs
		a, b, operation,
		// Outputs
		Sa_0, Sb_0, ShiftDet_0[5:0], InputExc_0[4:0], Aout_0[6:0], Bout_0[6:0], Opout_0) ;
		
	// Prepare the operands for alignment and check for exceptions
	FPAddSub_AlignModule AlignModule
	(	// Inputs
		aout_1[6:0], bout_1[6:0], shiftdet_1[5:0],
		// Outputs
		CExp_1[2:0], MaxAB_1, Shift_1[2:0], MminS_1[3:0], Mmax_1[3:0]) ;	

		
	logic [7:0] shifted_out;
	FP8_AlignShift AlignShift (.mantissa_in({1'b1,MminS_1[3:0]}), .shift_amt(Shift_1[2:0]), .shifted_out(shifted_out[7:0]));

		
	logic is_subnormal_max ;
	assign is_subnormal_max = (CExp_1==3'b000);
	logic [4:0] Mmax_1_proc;
	assign Mmax_1_proc = is_subnormal_max ? {1'b0, Mmax_1[3:0]} : {1'b1, Mmax_1[3:0]};

	// Perform mantissa addition
	FP8_ExecutionModule ExecutionModule
	(  // Inputs
		Mmax_1_proc[4:0], shifted_out[7:0], Sa_0, Sb_0, MaxAB_1,Opout_0,
		// Outputs
		Sum_4[8:0], PSgn_4, Opr_4) ;
	
		/*
	// Prepare normalization of result
	FPAddSub_NormalizeModule NormalizeModule
	(  // Inputs
		pipe_5[32:0], 
		// Outputs
		SumS_5[32:0], Shift_5[4:0]) ;
					
	// Normalization Shift Stage 1
	FPAddSub_NormalizeShift1 NormalizeShift1
	(  // Inputs
		pipe_6[32:0], pipe_6[54:51],
		// Outputs
		SumS_7[32:0]) ;
		
	// Normalization Shift Stage 3 and final guard, sticky and round bits
	FPAddSub_NormalizeShift2 NormalizeShift2
	(  // Inputs
		pipe_7[32:0], pipe_7[45:38], pipe_7[55:51],
		// Outputs
		NormM_8[22:0], NormE_8[8:0], ZeroSum_8, NegE_8, R_8, S_8, FG_8) ;

		*/

	logic g,r,s,is_zero;

	FP8_NormalizeCombined Normalize (Sum_4[8:0], CExp_1[2:0],NormM_8[3:0],NormE_8[2:0],g,r,s,is_zero,negE); 


	// Round and put result together
	FPAddSub_RoundModule RoundModule
	(  // Inputs
		 is_zero, NormE_8[2:0], NormM_8[3:0], r, s, g, Sa_0, Sb_0, Opr_4,MaxAB_1, 
		// Outputs
		P_int[7:0], EOF) ;
	
	// Check for exceptions
	FPAddSub_ExceptionModule Exceptionmodule
	(  // Inputs
		//Z nege r s InputExc EOF P Flags
		P_int[7:0], negE, r, s, InputExc_0[4:0], EOF, 
		// Outputs
		result[7:0], flags[4:0]) ;			





	always_comb begin	
		if(rst) begin
			pipe_1 = 0;
			pipe_2 = 0;
			pipe_3 = 0;
			pipe_4 = 0;
			pipe_5 = 0;
			pipe_6 = 0;
			pipe_7 = 0;
			pipe_8 = 0;
			pipe_9 = 0;
		end 
		else begin
	//  Pipe1 old : 0-4 InputExc_0, 5-14 ShiftDet_0 , 15 Sb_0, 16 Sa_0,
	//  47-17 Bout_0, 78-48 Bout_0, 79 Opout_0 
	//	pipe_1 <= {Opout_0, Aout_0[30:0], Bout_0[30:0], Sa_0, Sb_0, ShiftDet_0[9:0], InputExc_0[4:0]} ;	
	//	---------------------------------------------------------------------------------------------
	//	new pipe_1 : 0-4 Input Exc, 5-11 ShiftDet_0, 12 Sb, 13 Sa,
	//	20-14 Bout_0, 27-21 Aout_0, 28 Opout_0	
			pipe_1 = {Opout_0, Aout_0[6:0], Bout_0[6:0], Sa_0, Sb_0, ShiftDet_0[6:0], InputExc_0[4:0]} ;	
			/* PIPE_2 :
				[67] operation
				[66] Sa_0
				[65] Sb_0
				[64] MaxAB_0
				[63:56] CExp_0
				[55:51] Shift_0
				[50:28] Mmax_0
				[27:23] InputExc_0
				[22:0] MminS_1
			*/
		       aout_1 = pipe_1[27:21];  //inputs to 
		       bout_1 = pipe_1[20:14];  //align module 
		       shiftdet_1 = pipe_1[10:5]; //

			//pipe_2 = {pipe_1[79], pipe_1[16:15], MaxAB_1, CExp_1[7:0], Shift_1[4:0], Mmax_1[22:0], pipe_1[4:0], MminS_1[22:0]} ;
			//pipe 2 old 
			//0-3 Mmin 
			//4-8 inputExc
			//9-12 Mmax 
			//13-15 Shift 
			//16-18 CExp 
			//19 MaxAB 
			//20 Sb 
			//21 Sa 
			//22 operation 	
			pipe_2 = {pipe_1[31], pipe_1[16:15], MaxAB_1, CExp_1[2:0], Shift_1[2:0], Mmax_1[3:0], pipe_1[4:0], MminS_1[3:0] } ;
			/* PIPE_3 :
				[22] operation
				[21] Sa_0
				[20] Sb_0
				[19] MaxAB_0
				[18:16] CExp_0
				[15:13] Shift_0
				[12:9] Mmax_0
				[8:4] InputExc_0
				[3:0] MminS_1
			*/
			pipe_3 = {pipe_2[22:4], MminS_2[4:0]} ;	
			/* PIPE_4 :
				[23] operation
				[22] Sa_0
				[21] Sb_0
				[20] MaxAB_0
				[19:17] CExp_0
				[16:14] Shift_0
				[13:10] Mmax_0
				[9:5] InputExc_0
				[4:0] Mmin_3
			*/					
			pipe_4 = {pipe_3[23:5], Mmin_3[4:0]} ;	
			/* PIPE_5 :
				[51] operation
				[50] PSgn_4
				[49] Opr_4
				[48] Sa_0
				[47] Sb_0
				[46] MaxAB_0
				[45:38] CExp_0
				[37:33] InputExc_0
				[32:0] Sum_4
			*/					
			pipe_5 = {pipe_4[68], PSgn_4, Opr_4, pipe_4[67:57], pipe_4[28:24], Sum_4[32:0]} ;
			/* PIPE_6 :
				[56] operation
				[55:51] Shift_5
				[50] PSgn_4
				[49] Opr_4
				[48] Sa_0
				[47] Sb_0
				[46] MaxAB_0
				[45:38] CExp_0
				[37:33] InputExc_0
				[32:0] Sum_4
			*/					
			pipe_6 = {pipe_5[51], Shift_5[4:0], pipe_5[50:33], SumS_5[32:0]} ;	
			/* pipe_7 :
				[56] operation
				[55:51] Shift_5
				[50] PSgn_4
				[49] Opr_4
				[48] Sa_0
				[47] Sb_0
				[46] MaxAB_0
				[45:38] CExp_0
				[37:33] InputExc_0
				[32:0] Sum_4
			*/						
			pipe_7 = {pipe_6[56:33], SumS_7[32:0]} ;	
			/* pipe_8:
				[54] FG_8 
				[53] operation
				[52] PSgn_4
				[51] Sa_0
				[50] Sb_0
				[49] MaxAB_0
				[48:41] CExp_0
				[40:36] InputExc_8
				[35:13] NormM_8 
				[12:4] NormE_8
				[3] ZeroSum_8
				[2] NegE_8
				[1] R_8
				[0] S_8
			*/				
			pipe_8 = {FG_8, pipe_7[56], pipe_7[50], pipe_7[48:33], NormM_8[22:0], NormE_8[8:0], ZeroSum_8, NegE_8, R_8, S_8} ;	
			/* pipe_9:
				[40:9] P_int
				[8] NegE_8
				[7] R_8
				[6] S_8
				[5:1] InputExc_8
				[0] EOF
			*/				
			pipe_9 = {P_int[31:0], pipe_8[2], pipe_8[1], pipe_8[0], pipe_8[40:36], EOF} ;	
		end
	end		
	
endmodule


`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
//
// Create Date:    	16:49:15 10/16/2012 
// Module Name:    	FPAddSub_AlignModule
// Project Name: 	 	Floating Point Project
// Author:			 	Fredrik Brosser
//
// Description:	 	The alignment module determines the larger input operand and
//							sets the mantissas, shift and common exponent accordingly.
//
//////////////////////////////////////////////////////////////////////////////////

module FPAddSub_AlignModule (
		A,
		B,
		ShiftDet,
		CExp,
		MaxAB,
		Shift,
		Mmin,
		Mmax
	);
	
	// Input ports
	input [6:0] A ;								// Input A, a 32-bit floating point number
	input [6:0] B ;								// Input B, a 32-bit floating point number
	input [5:0] ShiftDet ;
	
	// Output ports
	output [2:0] CExp ;							// Common Exponent
	output MaxAB ;									// Incidates larger of A and B (0/A, 1/B)
	output [2:0] Shift ;							// Number of steps to smaller mantissa shift right
	output [3:0] Mmin ;							// Smaller mantissa 
	output [3:0] Mmax ;							// Larger mantissa
	
	// Internal signals
	//wire BOF ;										// Check for shifting overflow if B is larger
	//wire AOF ;										// Check for shifting overflow if A is larger
	
	assign MaxAB = (A[6:0] < B[6:0]) ;	
	//assign BOF = ShiftDet[9:5] < 25 ;		// Cannot shift more than 25 bits
	//assign AOF = ShiftDet[4:0] < 25 ;		// Cannot shift more than 25 bits
	
	// Determine final shift value
	//assign Shift = MaxAB ? (BOF ? ShiftDet[9:5] : 5'b11001) : (AOF ? ShiftDet[4:0] : 5'b11001) ;
	
	assign Shift = MaxAB ? ShiftDet[5:3] : ShiftDet[2:0] ;
	
	// Take out smaller mantissa and append shift space
	assign Mmin = MaxAB ? A[3:0] : B[3:0] ; 
	
	// Take out larger mantissa	
	assign Mmax = MaxAB ? B[3:0]: A[3:0] ;	
	
	// Common exponent
	assign CExp = (MaxAB ? B[6:4] : A[6:4]) ;		
	
endmodule

`timescale 1ns / 1ps


module FPAddSub_ExceptionModule(
		Z,
		NegE,
		R,
		S,
		InputExc,
		EOF,
		P,
		Flags
    );
	 
	// Input ports
	input [7:0] Z	;					// Final product
	input NegE ;						// Negative exponent?
	input R ;							// Round bit
	input S ;							// Sticky bit
	input [4:0] InputExc ;			// Exceptions in inputs A and B
	input EOF ;
	
	// Output ports
	output [7:0] P ;					// Final result
	output [4:0] Flags ;				// Exception flags
	
	// Internal signals
	logic Overflow ;					// Overflow flag
	logic Underflow ;					// Underflow flag
	logic DivideByZero ;				// Divide-by-Zero flag (always 0 in Add/Sub)
	logic Invalid ;						// Invalid inputs or result
	logic Inexact ;						// Result is inexact because of rounding
	
	// Exception flags
	
	// Result is too big to be represented
	assign Overflow = EOF | InputExc[1] | InputExc[0] ;
	
	// Result is too small to be represented
	assign Underflow = NegE & (R | S);
	
	// Infinite result computed exactly from finite operands
	assign DivideByZero = &(Z[6:4]) & ~|(Z[6:4]) & ~InputExc[1] & ~InputExc[0];
	
	// Invalid inputs or operation
	assign Invalid = |(InputExc[4:2]) ;
	
	// Inexact answer due to rounding, overflow or underflow
	assign Inexact = (R | S) | Overflow | Underflow;
	
	// Put pieces together to form final result
	assign P = Z ;
	
	// Collect exception flags	
	assign Flags = {Overflow, Underflow, DivideByZero, Invalid, Inexact} ; 	
	
endmodule

`timescale 1ns / 1ps

//////////////////////////////////////////////////////////////////////////////////
//
// Create Date:    11:35:05 09/05/2012 
// Module Name:    FPAddSub_ExecutionModule 
// Project Name: 	 Floating Point Project
// Author:			 Fredrik Brosser
//
// Description:	 Module that executes the addition or subtraction on mantissas.
//
//////////////////////////////////////////////////////////////////////////////////

/*
module FPAddSub_ExecutionModule(
		Mmax,
		Mmin,
		Sa,
		Sb,
		MaxAB,
		OpMode,
		Sum,
		PSgn,
		Opr
    );

	// Input ports
	input [22:0] Mmax ;					// The larger mantissa
	input [23:0] Mmin ;					// The smaller mantissa
	input Sa ;								// Sign bit of larger number
	input Sb ;								// Sign bit of smaller number
	input MaxAB ;							// Indicates the larger number (0/A, 1/B)
	input OpMode ;							// Operation to be performed (0/Add, 1/Sub)
	
	// Output ports
	output [32:0] Sum ;					// The result of the operation
	output PSgn ;							// The sign for the result
	output Opr ;							// The effective (performed) operation

	assign Opr = (OpMode^Sa^Sb); 		// Resolve sign to determine operation

	// Perform effective operation
	assign Sum = (OpMode^Sa^Sb) ? ({1'b1, Mmax, 8'b00000000} - {Mmin, 8'b00000000}) : ({1'b1, Mmax, 8'b00000000} + {Mmin, 8'b00000000}) ;
	
	// Assign result sign
	assign PSgn = (MaxAB ? Sb : Sa) ;

endmodule
*/

module FP8_ExecutionModule(
    input  [4:0] Mmax,       // Larger mantissa (includes hidden 1)
    input  [7:0] Mmin,       // Smaller mantissa (includes GRS bits)
    input        Sa,         // Sign of larger operand
    input        Sb,         // Sign of smaller operand
    input        MaxAB,      // 0 = A was max, 1 = B was max
    input        OpMode,     // 0 = Add, 1 = Sub

    output [8:0] Sum,        // 9-bit result with overflow headroom
    output       PSgn,       // Result sign
    output       Opr         // Effective operation performed
);

    assign Opr  = OpMode ^ Sa ^ Sb;   // Resolve actual operation (add or sub)
    assign Sum  = (Opr == 1'b1) 
                    ? ({1'b0, Mmax, 3'b000} - {1'b0, Mmin}) // Sub
                    : ({1'b0, Mmax, 3'b000} + {1'b0, Mmin}); // Add
    assign PSgn = MaxAB ? Sb : Sa;

endmodule


`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
//
// Create Date:    16:49:36 10/16/2012 
// Module Name:    FPAddSub_NormalizeShift1 
// Project Name: 	 Floating Point Project
// Author:			 Fredrik Brosser
//
// Description:	 Normalization shift stage 1, performs 12|8|4|3|2|1|0 shift
//
//////////////////////////////////////////////////////////////////////////////////

module FPAddSub_NormalizeShift1(
		MminP,
		Shift,
		Mmin
	);
	
	// Input ports
	input [32:0] MminP ;						// Smaller mantissa after 16|12|8|4 shift
	input [3:0] Shift ;						// Shift amount
	
	// Output ports
	output [32:0] Mmin ;						// The smaller mantissa
	
	reg	  [32:0]		Lvl2 = 0;
	logic    [65:0]    Stage1;	
	reg	  [32:0]		Lvl3 = 0;
	logic    [65:0]    Stage2;	
	integer           i;               	// Loop variable
	
	assign Stage1 = {MminP, MminP};

	always @(*) begin    					// Rotate {0 | 4 | 8 | 12} bits
	  case (Shift[3:2])
			// Rotate by 0
			2'b00: Lvl2 <= Stage1[32:0];       		
			// Rotate by 4
			2'b01: begin for (i=65; i>=33; i=i-1) begin Lvl2[i-33] <= Stage1[i-4]; end Lvl2[3:0] <= 0; end
			// Rotate by 8
			2'b10: begin for (i=65; i>=33; i=i-1) begin Lvl2[i-33] <= Stage1[i-8]; end Lvl2[7:0] <= 0; end
			// Rotate by 12
			2'b11: begin for (i=65; i>=33; i=i-1) begin Lvl2[i-33] <= Stage1[i-12]; end Lvl2[11:0] <= 0; end
	  endcase
	end
	
	assign Stage2 = {Lvl2, Lvl2};

	always @(*) begin   				 		// Rotate {0 | 1 | 2 | 3} bits
	  case (Shift[1:0])
			// Rotate by 0
			2'b00:  Lvl3 <= Stage2[32:0];
			// Rotate by 1
			2'b01: begin for (i=65; i>=33; i=i-1) begin Lvl3[i-33] <= Stage2[i-1]; end Lvl3[0] <= 0; end 
			// Rotate by 2
			2'b10: begin for (i=65; i>=33; i=i-1) begin Lvl3[i-33] <= Stage2[i-2]; end Lvl3[1:0] <= 0; end
			// Rotate by 3
			2'b11: begin for (i=65; i>=33; i=i-1) begin Lvl3[i-33] <= Stage2[i-3]; end Lvl3[2:0] <= 0; end
	  endcase
	end
	
	// Assign outputs
	assign Mmin = Lvl3;						// Take out smaller mantissa			
	
endmodule
`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
//
// Create Date:    17:34:18 10/16/2012 
// Module Name:    FPAddSub_NormalizeShift2 
// Project Name: 	 Floating Point Project
// Author:			 Fredrik Brosser
//
// Description:	 Normalization shift stage 2, calculates post-normalization
//						 mantissa and exponent, as well as the bits used in rounding		
//
//////////////////////////////////////////////////////////////////////////////////

module FPAddSub_NormalizeShift2(
		PSSum,
		CExp,
		Shift,
		NormM,
		NormE,
		ZeroSum,
		NegE,
		R,
		S,
		FG
	);
	
	// Input ports
	input [32:0] PSSum ;					// The Pre-Shift-Sum
	input [7:0] CExp ;
	input [4:0] Shift ;					// Amount to be shifted

	// Output ports
	output [22:0] NormM ;				// Normalized mantissa
	output [8:0] NormE ;					// Adjusted exponent
	output ZeroSum ;						// Zero flag
	output NegE ;							// Flag indicating negative exponent
	output R ;								// Round bit
	output S ;								// Final sticky bit
	output FG ;

	// Internal signals
	logic MSBShift ;						// Flag indicating that a second shift is needed
	logic [8:0] ExpOF ;					// MSB set in sum indicates overflow
	logic [8:0] ExpOK ;					// MSB not set, no adjustment
	
	// Calculate normalized exponent and mantissa, check for all-zero sum
	assign MSBShift = PSSum[32] ;		// Check MSB in unnormalized sum
	assign ZeroSum = ~|PSSum ;			// Check for all zero sum
	assign ExpOK = CExp - Shift ;		// Adjust exponent for new normalized mantissa
	assign NegE = ExpOK[8] ;			// Check for exponent overflow
	assign ExpOF = CExp - Shift + 1'b1 ;		// If MSB set, add one to exponent(x2)
	assign NormE = MSBShift ? ExpOF : ExpOK ;			// Check for exponent overflow
	assign NormM = PSSum[31:9] ;		// The new, normalized mantissa
	
	// Also need to compute sticky and round bits for the rounding stage
	assign FG = PSSum[8] ; 
	assign R = PSSum[7] ;
	assign S = |PSSum[6:0] ;
	
endmodule

`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
//
// Create Date:    	16:49:15 10/16/2012 
// Module Name:    	FPAddSub_PrealignModule
// Project Name: 	 	Floating Point Project
// Author:			 	Fredrik Brosser
//
// Description:	 	The pre-alignment module is responsible for taking the inputs
//							apart and checking the parts for exceptions.
//							The exponent difference is also calculated in this module.
//
//////////////////////////////////////////////////////////////////////////////////

module FPAddSub_PrealignModule(
		A,
		B,
		operation,
		Sa,
		Sb,
		ShiftDet,
		InputExc,
		Aout,
		Bout,
		Opout
	);
	
	// Input ports
	input [7:0] A ;										// Input A, a 32-bit floating point number
	input [7:0] B ;										// Input B, a 32-bit floating point number
	input operation ;
	
	// Output ports
	output Sa ;												// A's sign
	output Sb ;												// B's sign
	output [5:0] ShiftDet ;
	output [4:0] InputExc ;								// Input numbers are exceptions
	output [6:0] Aout ;
	output [6:0] Bout ;
	output Opout ;
	
	// Internal signals									// If signal is high...
	logic ANaN ;												// A is a NaN (Not-a-Number)
	logic BNaN ;												// B is a NaN
	logic AInf ;												// A is infinity
	logic BInf ;												// B is infinity
	logic [2:0] DAB  ;
	logic [2:0] ExpB ;										// ExpA - ExpB					
	logic [2:0] DBA  ;
	logic [2:0] ExpA ;	// ExpB - ExpA	
        
	assign  ExpA = A[6:4];
        assign  ExpB = B[6:4];
        assign  DAB = (ExpA >= ExpB) ? (ExpA - ExpB) : 3'b0;
        assign  DBA = (ExpB >= ExpA) ? (ExpB - ExpA) : 3'b0;
	
	assign ANaN = &(A[6:4]) & |(A[3:0]) ;		// All one exponent and not all zero mantissa - NaN
	assign BNaN = &(B[6:4]) & |(B[3:0]);		// All one exponent and not all zero mantissa - NaN
	assign AInf = &(A[6:4]) & ~|(A[3:0]) ;	// All one exponent and all zero mantissa - Infinity
	assign BInf = &(B[6:4]) & ~|(B[3:0]) ;	// All one exponent and all zero mantissa - Infinity
	
	// Put all flags into exception vector
	assign InputExc = {(ANaN | BNaN | AInf | BInf), ANaN, BNaN, AInf, BInf} ;
	
	
	assign Sa = A[7] ;									// A's sign bit
	assign Sb = B[7] ;									// B's sign	bit
	assign ShiftDet = {DBA[2:0], DAB[2:0]} ;		// Shift data
	assign Opout = operation ;
	assign Aout = A[6:0] ;
	assign Bout = B[6:0] ;
	
endmodule

`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
//
// Create Date:    11:33:28 09/11/2012 
// Module Name:    FPAddSub_RoundModule 
// Project Name: 	 Floating Point Project
// Author:			 Fredrik Brosser
//
// Description:	 Performs 'Round to nearest, tie to even'-rounding on the
//						 normalized mantissa according to the G, R, S bits. Calculates
//						 final result and checks for exponent overflow.
//
//////////////////////////////////////////////////////////////////////////////////

module FPAddSub_RoundModule(
		ZeroSum,
		NormE,
		NormM,
		R,
		S,
		G,
		Sa,
		Sb,
		Ctrl,
		MaxAB,
		Z,
		EOF
    );

	// Input ports
	input ZeroSum ;					// Sum is zero
	input [2:0] NormE ;				// Normalized exponent
	input [3:0] NormM ;				// Normalized mantissa
	input R ;							// Round bit
	input S ;							// Sticky bit
	input G ;
	input Sa ;							// A's sign bit
	input Sb ;							// B's sign bit
	input Ctrl ;						// Control bit (operation)
	input MaxAB ;
	
	// Output ports
	output [7:0] Z ;					// Final result
	output EOF ;
	
	// Internal signals
	logic [4:0] RoundUpM ;			// Rounded up sum with room for overflow
	logic [3:0] RoundM ;				// The final rounded sum
	logic [3:0] RoundE ;				// Rounded exponent (note extra bit due to poential overflow	)
	logic RoundUp ;						// Flag indicating that the sum should be rounded up
	logic ExpAdd ;						// May have to add 1 to compensate for overflow 
	logic RoundOF ;						// Rounding overflow
	
	// The cases where we need to round upwards (= adding one) in Round to nearest, tie to even
	assign RoundUp = (G & ((R | S) | NormM[0])) ;
	
	// Note that in the other cases (rounding down), the sum is already 'rounded'
	assign RoundUpM = (NormM + 1) ;								// The sum, rounded up by 1
	assign RoundM = (RoundUp ? RoundUpM[3:0] : NormM) ; 	// Compute final mantissa	
	assign RoundOF = RoundUp & RoundUpM[4] ; 				// Check for overflow when rounding up

	// Calculate post-rounding exponent
	assign ExpAdd = (RoundOF ? 1'b1 : 1'b0) ; 				// Add 1 to exponent to compensate for overflow
	assign RoundE = ZeroSum ? 8'b00000000 : (NormE + ExpAdd) ; 							// Final exponent

	// If zero, need to determine sign according to rounding
	assign FSgn = (ZeroSum & (Sa ^ Sb)) | (ZeroSum ? (Sa & Sb & ~Ctrl) : ((~MaxAB & Sa) | ((Ctrl ^ Sb) & (MaxAB | Sa)))) ;

	// Assign final result
	assign Z = {FSgn, RoundE[2:0], RoundM[3:0]} ;
	
	// Indicate exponent overflow
	assign EOF = RoundE[3];
	
endmodule

module FP8_NormalizeCombined (
    input  logic [8:0]  psum,       // Pre-normalized mantissa (with hidden bit)
    input  logic [2:0]  exp_in,     // Input exponent (3-bit)
    output logic [3:0]  norm_mant,  // Normalized mantissa (4 bits)
    output logic [2:0]  norm_exp,   // Normalized exponent
    output logic        g, r, s,    // Guard, Round, Sticky bits
    output logic        is_zero,negE     // Output is zero
);

    logic [2:0] lz_count;          // Leading zero count
    logic [7:0] shifted;           // Shifted mantissa
    logic [3:0] grs_shift_amt;     // Total shift amount (max 7)
    logic [7:0] sticky_mask;
    logic [2:0] exp_temp;
    logic [3:0] sub_exp;
    
    // --- Leading Zero Detection ---
    always_comb begin
        unique casez (psum)
            8'b1???????: lz_count = 3'd0;
            8'b01??????: lz_count = 3'd1;
            8'b001?????: lz_count = 3'd2;
            8'b0001????: lz_count = 3'd3;
            8'b00001???: lz_count = 3'd4;
            8'b000001??: lz_count = 3'd5;
            8'b0000001?: lz_count = 3'd6;
            8'b00000001: lz_count = 3'd7;
            default:     lz_count = 3'd7;
        endcase
    end

    // --- Shift the mantissa left by lz_count ---
    //assign shifted = psum << lz_count;

    assign shifted = psum ; 

    // --- GRS bits extraction ---
    assign norm_mant = shifted[7:4];
    assign g = shifted[3];
    assign r = shifted[2];
    assign s = |shifted[1:0];  // Sticky bit is OR of lower bits

    // --- Exponent adjustment ---
    assign sub_exp = psum[8]?({1'b0,exp_in}+1'b1):{1'b0,exp_in};
    // assign sub_exp  = {1'b0, exp_in} - {1'b0, lz_count};  // 4-bit subtract
    assign norm_exp = (psum == 8'b0) ? 3'd0 : sub_exp[2:0];
    assign negE     = sub_exp[3];                         // MSB indicates underflow

    // --- Zero detection ---
    assign is_zero = (psum == 8'b0);

endmodule


module FP8_AlignShift (
    input  logic [4:0] mantissa_in,   // 1 hidden bit + 4-bit mantissa
    input  logic [2:0] shift_amt,     // Exponent difference (0–7)
    output logic [7:0] shifted_out    // Aligned mantissa with GRS [4:0 + GRS:3]
);

    logic [7:0] shifted_temp;
    logic       sticky_bit;

    always_comb begin
        // Right shift by shift_amt
        shifted_temp = {mantissa_in, 3'b000} >> shift_amt;

        // Compute sticky bit: any 1 in dropped bits?
        case (shift_amt)
            3'd0: sticky_bit = 1'b0;
            3'd1: sticky_bit = |{mantissa_in[0]};
            3'd2: sticky_bit = |{mantissa_in[1:0]};
            3'd3: sticky_bit = |{mantissa_in[2:0]};
            3'd4: sticky_bit = |{mantissa_in[3:0]};
            3'd5: sticky_bit = |{mantissa_in[4:0]};
            3'd6,
            3'd7: sticky_bit = |mantissa_in;
            default: sticky_bit = 1'b0;
        endcase
    end

    // Assign shifted + GRS output
    assign shifted_out = {shifted_temp[7:1], sticky_bit}; // G:bit 2, R:bit 1, S:bit 0

endmodule

