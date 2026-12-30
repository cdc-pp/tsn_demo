`timescale 1ns/1ps
    typedef enum {CONSTANT,INCREASE,DECREASE,RANDOM} payload_in_mode ;
class udp_frame;

    rand logic [47:0]                   dmac                        ;
    rand logic [47:0]                   smac                        ;
    rand logic [15:0]                   frame_type                  ;

    rand logic [3:0]                    version                     ;//IPv4 固定为 4
    rand logic [3:0]                    IHL                         ;//固定 5 
    rand logic [5:0]                    DSCP                        ;//优先级
    rand logic [1:0]                    ECN                         ;//默认0
    rand logic [15:0]                   total_len                   ;//IP 首部 + IP 数据，最大 65535 字节
    rand logic [15:0]                   ident                       ;//用txlist_id 填充
    rand logic                          flag_0                      ;//bit0 默认0
    rand logic                          flag_df                     ;//1 -- 不分片  0 -- 分片报文
    rand logic                          flag_mf                     ;//1 -- 表示后面“还有分片”  0 -- 表示最后一个分片
    rand logic [12:0]                   offset_8byte                ;//以 8 字节为单位
    rand logic [7:0]                    TTL                         ;//默认FF
    rand logic [7:0]                    protocol                    ;//默认UDP 8'd17
    rand logic [15:0]                   head_checksum               ;//校验和
    rand logic [31:0]                   sip                         ;
    rand logic [31:0]                   dip                         ;

    rand logic [15:0]                   udp_sport                   ;
    rand logic [15:0]                   udp_dport                   ;
    rand logic [15:0]                   udp_len                     ;
    rand logic [15:0]                   udp_checksum                ;

    rand logic [7:0]                    payload[]                   ;
    rand bit   [27:0]                   payload_len                 ; //

    bit        [ 7:0]                   udp_frame_data[]             ;

    
    constraint c_frame_type{
        frame_type == 16'h0806;
        version    == 4'h4;
        ECN        == 2'h0;
        protocol   == 8'h7;
 
        if (DSCP != 5) {
            flag_0 == 0 ;
            flag_df == 1 ;
            flag_mf == 0 ;
        }
    };

//---------------------------------------------------------------------------------------
// 组包                                                                                    
//---------------------------------------------------------------------------------------
    function int frame_pack() ;
        int idx,len,pld_dword_len;
        bit [47:0]      d_mac;
        bit [47:0]      s_mac;
        bit [15:0]      f_type;

        bit [159:0]     ipv4_head_data            ;
        bit [63:0]      udp_head_data             ;


        d_mac = dmac;
        s_mac = smac;
        f_type = frame_type;

        ipv4_head_data = {
                            version       ,
                            IHL           ,
                            DSCP          ,
                            ECN           ,
                            total_len     ,
                            ident         ,
                            flag_0        ,
                            flag_df       ,
                            flag_mf       ,
                            offset_8byte  ,
                            TTL           ,
                            protocol      ,
                            head_checksum ,
                            sip           ,
                            dip           
                        };

        udp_head_data = {
                            udp_sport   ,
                            udp_dport   ,
                            udp_len     ,
                            udp_checksum
                        };

        len = 6 + 6 + 2 + 20 + 8 + payload_len;
        udp_frame_data = new[len];
        for(int i=0;i<6;i++)
            udp_frame_data[idx++]=d_mac[47-i*8 -: 8];
        
        for(int i=0;i<6;i++)
            udp_frame_data[idx++]=s_mac[47-i*8 -: 8];
        
        for(int i=0;i<2;i++)
            udp_frame_data[idx++]=f_type[15-i*8 -: 8];
        
        for(int i=0;i<20;i++)
            udp_frame_data[idx++]=ipv4_head_data[159-i*8 -: 8];
        
        for(int i=0;i<8;i++)
            udp_frame_data[idx++]=udp_head_data[i];
        
        for(int i=0;i<payload_len;i++)
            udp_frame_data[idx++]=payload[i];
        return len;
    endfunction

//---------------------------------------------------------------------------------------
// 复制                                                                                    
//---------------------------------------------------------------------------------------

    function void copy(udp_frame fr);
        this.dmac              = fr.dmac          ;
        this.smac              = fr.smac          ;
        this.frame_type        = fr.frame_type    ;
        this.version           = fr.version       ;
        this.IHL               = fr.IHL           ;
        this.DSCP              = fr.DSCP          ;
        this.ECN               = fr.ECN           ;
        this.total_len         = fr.total_len     ;
        this.ident             = fr.ident         ;
        this.flag_0            = fr.flag_0        ;
        this.flag_df           = fr.flag_df       ;
        this.flag_mf           = fr.flag_mf       ;
        this.offset_8byte      = fr.offset_8byte  ;
        this.TTL               = fr.TTL           ;
        this.protocol          = fr.protocol      ;
        this.head_checksum     = fr.head_checksum ;
        this.sip               = fr.sip           ;
        this.dip               = fr.dip           ;
        this.udp_sport         = fr.udp_sport     ;
        this.udp_dport         = fr.udp_dport     ;
        this.udp_len           = fr.udp_len       ;
        this.udp_checksum      = fr.udp_checksum  ;

        this.payload_len       = fr.payload_len;
        this.payload           = new[fr.payload.size()] (fr.payload);
        this.udp_frame_data    = new[fr.udp_frame_data.size()] (fr.udp_frame_data);
                                                    
    endfunction
//---------------------------------------------------------------------------------------
// 常量配置                                                                                    
//---------------------------------------------------------------------------------------
    
    function void payload_set(payload_in_mode pld_mode, 
                            bit   [7:0]     const_data
                            ) ;
        case(pld_mode)
            CONSTANT:begin 
                foreach(payload[i])
                        payload[i] =   const_data       ;
            end 
            INCREASE:begin
                int a;
                a=payload.size();
                foreach(payload[i])
                        payload[i] =   i       ;
                if(a>8)
                    {payload[a-4],payload[a-3],payload[a-2],payload[a-1]}=32'h300c300c;

            end
            DECREASE:begin 
                foreach(payload[i])
                        payload[i] =   255-i       ;
            end
            RANDOM  :begin
                int a;
                a=payload.size();
                if(a>=12)
                begin
                    bit[31:0] fcs;
                    {payload[0],payload[1],payload[2],payload[3]}=32'h52545053;
                    {payload[a-8],payload[a-7],payload[a-6],payload[a-5]}=32'hdeaddead;
                    {payload[a-4],payload[a-3],payload[a-2],payload[a-1]}=32'h0;
                    // fcs=fcs_cal(payload);
                    // {payload[a-4],payload[a-3],payload[a-2],payload[a-1]}=fcs;
                end
            end
        endcase 
    endfunction 
//---------------------------------------------------------------------------------------
// 打印                                                                                    
//---------------------------------------------------------------------------------------

    function void print();
        $display("Payload:");
        for(int i=0;i<payload_len;i++)
        begin
            $write("%2h ",payload[i]);
            if((i+1)%32==0) $write("\n");
            else if((i+1)%8==0) $write(" -  ");
        end
        $write("\n");
    endfunction



endclass 
