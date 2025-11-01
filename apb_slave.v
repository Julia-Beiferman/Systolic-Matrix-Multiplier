
`define REG_ADDRWIDTH 10
`define REG_DATAWIDTH 5
`define REG_STRT_ADDR 1
`define REG_DONE_ADDR 2

module apb_slave(
    input                             PCLK,
    input                             PRESETn,
    input        [`REG_ADDRWIDTH-1:0] PADDR,
    input                             PWRITE,
    input                             PSEL,
    input                             PENABLE,
    input        [`REG_DATAWIDTH-1:0] PWDATA,
    output reg   [`REG_DATAWIDTH-1:0] PRDATA,
    output reg                        PREADY,
    output reg start,
    input done, 
    output reg     [7:0]  addr_stride_a, 
    output reg     [7:0]  addr_stride_b, 
    output reg     [7:0]  addr_stride_c, 
    output reg     [9:0]  addr_mat_a, 
    output reg     [9:0]  addr_mat_b, 
    output reg     [9:0]  addr_mat_c,
    input [4:0] flags 

);

logic clk ; 
assign clk = PCLK; 

localparam FLAGS_ADDR = 'd56;
localparam START_ADDR='d0; 
localparam DONE_ADDR='d1;
localparam STRIDE_A_ADDR = 'd2; 
localparam STRIDE_B_ADDR = 'd10; 
localparam STRIDE_C_ADDR = 'd18; 
localparam MATADDR_A_ADDR = 'd26;
localparam MATADDR_B_ADDR = 'd36;
localparam MATADDR_C_ADDR = 'd46;

typedef enum logic [1:0] {
  IDLE         = 2'b00,
  SETUP        = 2'b01,
  READ_ACCESS  = 2'b10,
  WRITE_ACCESS = 2'b11
} state_t;

state_t current_state, next_state;
logic [4:0] next_prdata;
logic [7:0] next_stride_a,next_stride_b,next_stride_c;
logic [9:0] next_mataddr_a,next_mataddr_b,next_mataddr_c;
logic next_start;

always_ff @(posedge clk or negedge PRESETn) begin
	if (!PRESETn) begin 
    current_state <= IDLE;
    PRDATA        <= '0;
    start 	<= '0; 
    addr_stride_a <= 8'b00000001;
    addr_stride_b <= 8'b00000001;
    addr_stride_c <= 8'b00000001;
    addr_mat_a <= '0;
    addr_mat_b <= '0;
    addr_mat_c <= '0;
    end else begin
    current_state <= next_state;
    PRDATA<= next_prdata;
    start 	<= next_start; 
    addr_stride_a <= next_stride_a;
    addr_stride_b <= next_stride_b;
    addr_stride_c <= next_stride_c;
    addr_mat_a <= next_mataddr_a;
    addr_mat_b <= next_mataddr_b;
    addr_mat_c <= next_mataddr_c;
end

end

always_comb begin
	/*
	next_start = '0; 
	next_stride_a = '0; 
	next_stride_b = '0; 
	next_stride_c = '0 ; 
	next_mataddr_a = '0; 
	next_mataddr_b = '0; 
	next_mataddr_c='0; 
*/

  case (current_state)
    IDLE:   begin      
	    next_state = PSEL? SETUP: IDLE;
    end
    SETUP: begin
     	    next_state = (PENABLE&!PWRITE)? READ_ACCESS:(PENABLE&&PWRITE)? WRITE_ACCESS: (PSEL)?SETUP:IDLE;
	    next_start = 1'b0; 
	    next_stride_a=1'b1;
	    next_stride_b=1'b1;
	    next_stride_c=1'b1;
	    next_mataddr_a=1'b0;
	    next_mataddr_b=1'b0;
	    next_mataddr_c=1'b0;
    end
    READ_ACCESS:  begin 
    	next_state = (PENABLE&PWRITE)?WRITE_ACCESS:(PENABLE&!PWRITE)? READ_ACCESS: (PSEL)?SETUP:IDLE;
	case (PADDR)
	       FLAGS_ADDR : next_prdata = flags;
	       DONE_ADDR  : next_prdata = {4'b0,done};	       
	       default : next_prdata = 5'b0; 
       endcase
		
    end
    WRITE_ACCESS: begin 
    next_state =  (PENABLE&PWRITE)?WRITE_ACCESS:(PENABLE&!PWRITE)? READ_ACCESS: (PSEL)?SETUP:IDLE;
    	case (PADDR) 
		STRIDE_A_ADDR: next_stride_a = PWDATA;
		STRIDE_B_ADDR: next_stride_b = PWDATA;
		STRIDE_C_ADDR: next_stride_c = PWDATA;
		START_ADDR :   next_start = PWDATA;
		MATADDR_A_ADDR: next_mataddr_a = PWDATA;
		MATADDR_B_ADDR: next_mataddr_b = PWDATA;
		MATADDR_C_ADDR:next_mataddr_c= PWDATA;
	endcase
    end
    default:      next_state = IDLE;
  endcase
end



endmodule
