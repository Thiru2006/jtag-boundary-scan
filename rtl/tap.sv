module tap(input wire tck,tms,tdi,trst_n,
           input wire [1:0] functional_out,pin_in,
           output wire [1:0] pin_out, output reg tdo);
    localparam RESET=0, IDLE=1, DRSEL=2, DRCAP=3, DRSHIFT=4, DREX1=5,
               DRPAUSE=6, DREX2=7, DRUPDATE=8, IRSEL=9, IRCAP=10,
               IRSHIFT=11, IREX1=12, IRPAUSE=13, IREX2=14, IRUPDATE=15;
    localparam EXTEST=2'b00, SAMPLE=2'b01, BYPASS=2'b11;

    reg [3:0] state,next_state,dr;
    reg [1:0] ir,instruction,drive;
    reg bypass_bit;
    wire boundary=(instruction==EXTEST || instruction==SAMPLE);

    assign pin_out=(instruction==EXTEST) ? drive : functional_out;

    always @* begin
        case (state)
            RESET:    next_state=tms?RESET:IDLE;
            IDLE:     next_state=tms?DRSEL:IDLE;
            DRSEL:    next_state=tms?IRSEL:DRCAP;
            DRCAP:    next_state=tms?DREX1:DRSHIFT;
            DRSHIFT:  next_state=tms?DREX1:DRSHIFT;
            DREX1:    next_state=tms?DRUPDATE:DRPAUSE;
            DRPAUSE:  next_state=tms?DREX2:DRPAUSE;
            DREX2:    next_state=tms?DRUPDATE:DRSHIFT;
            DRUPDATE: next_state=tms?DRSEL:IDLE;
            IRSEL:    next_state=tms?RESET:IRCAP;
            IRCAP:    next_state=tms?IREX1:IRSHIFT;
            IRSHIFT:  next_state=tms?IREX1:IRSHIFT;
            IREX1:    next_state=tms?IRUPDATE:IRPAUSE;
            IRPAUSE:  next_state=tms?IREX2:IRPAUSE;
            IREX2:    next_state=tms?IRUPDATE:IRSHIFT;
            IRUPDATE: next_state=tms?DRSEL:IDLE;
            default:  next_state=RESET;
        endcase
    end

    always @(posedge tck or negedge trst_n) begin
        if (!trst_n) begin
            state<=RESET; ir<=0; dr<=0; bypass_bit<=0;
        end else begin
            state<=next_state;
            case (state)
                IRCAP:   ir<=2'b01;
                IRSHIFT: ir<={tdi,ir[1]};
                DRCAP:   if (boundary) dr<={pin_in,pin_out}; else bypass_bit<=0;
                DRSHIFT: if (boundary) dr<={tdi,dr[3:1]}; else bypass_bit<=tdi;
                default: ;
            endcase
        end
    end

    always @(negedge tck or negedge trst_n) begin
        if (!trst_n) begin
            instruction<=BYPASS; drive<=0; tdo<=0;
        end else begin
            if (state==RESET) instruction<=BYPASS;
            if (state==IRUPDATE) instruction<=ir;
            if (state==DRUPDATE && boundary) drive<=dr[1:0];
            case (state)
                IRSHIFT: tdo<=ir[0];
                DRSHIFT: tdo<=boundary?dr[0]:bypass_bit;
                default: tdo<=0;
            endcase
        end
    end
endmodule
