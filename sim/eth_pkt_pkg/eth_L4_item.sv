typedef enum {UDP,TCP,ICMP,IGMP,L4_NONE} def_L4_type;
parameter UDP_HEADER_LENGTH     = 8;
parameter TCP_HEADER_LENGTH     = 20;
parameter ICMP_HEADER_LENGTH    = 8;
parameter IGMP_HEADER_LENGTH    = 8;
parameter AVTP_HEADER_LENGTH    = 32;
parameter ARP_DATA_LENGTH       = 28;
parameter PFC_DATA_LENGTH       = 18;
parameter ETH_TYPE_IPV4         = 16'h0800;
parameter ETH_TYPE_IPV6         = 16'h86dd;
parameter ETH_TYPE_ARP          = 16'h0806;
parameter ETH_TYPE_AVTP         = 16'h22F0;
parameter ETH_TYPE_PTP          = 16'h88F7;//gPTP
parameter ETH_TYPE_AUTH         = 16'h888E;//IEEE802.1x, Authenticator
parameter ETH_TYPE_MAC_CTL      = 16'h8808;
parameter VLAN_FLAG             = 16'h8100;
parameter R_TAG_FLAG            = 16'hF1C1;
parameter PFC_OPCODE            = 16'h0101;
parameter L3_UDP_PROTOCOL       = 8'h11;
parameter L3_TCP_PROTOCOL       = 8'h06;
parameter L3_ICMPV4_PROTOCOL    = 8'h01;
parameter L3_IGMPV4_PROTOCOL    = 8'h02;
parameter L3_ICMPV6_PROTOCOL    = 8'h3a;

class eth_L4_item extends eth_base_item;

    rand def_L4_type L4_type;

    rand bit[15:0]   udp_dport;
    rand bit[15:0]   udp_sport;
    rand bit[15:0]   udp_len;
    rand bit[15:0]   udp_chksum;

    rand bit[15:0]   tcp_dport;
    rand bit[15:0]   tcp_sport;
    rand bit[31:0]   tcp_sn;
    rand bit[31:0]   tcp_ack;
    rand bit[3:0]    tcp_offset;
    rand bit         tcp_flag_urg;
    rand bit         tcp_flag_ack;
    rand bit         tcp_flag_psh;
    rand bit         tcp_flag_rst;
    rand bit         tcp_flag_syn;
    rand bit         tcp_flag_fin;
    rand bit[15:0]   tcp_window;
    rand bit[15:0]   tcp_chksum;
    rand bit[15:0]   tcp_urg_ptr;

    rand bit[7:0]   icmp_type;
    rand bit[7:0]   icmp_code;
    rand bit[15:0]  icmp_chksum;
    rand bit[15:0]  icmp_id;
    rand bit[15:0]  icmp_seq;//flowing with data bytes

    rand bit[3:0]   igmp_ver;
    rand bit[3:0]   igmp_type;
    rand bit[7:0]   igmp_chksum;
    rand bit[31:0]  igmp_group_address;

    rand bit        set_L4_chksum_zeros;
    rand bit        set_udp_len;

    bit[7:0]        L4_header[];

    `uvm_object_utils_begin(eth_L4_item)
        `uvm_field_enum(def_L4_type,L4_type,UVM_DEFAULT)
        `uvm_field_int(udp_dport,UVM_DEFAULT)
        `uvm_field_int(udp_sport,UVM_DEFAULT)
        `uvm_field_int(udp_len,UVM_DEFAULT)
        `uvm_field_int(udp_chksum,UVM_DEFAULT)
        `uvm_field_int(tcp_dport,UVM_DEFAULT)
        `uvm_field_int(tcp_sport,UVM_DEFAULT)
        `uvm_field_int(tcp_sn,UVM_DEFAULT)
        `uvm_field_int(tcp_ack,UVM_DEFAULT)
        `uvm_field_int(tcp_offset,UVM_DEFAULT)
        `uvm_field_int(tcp_flag_urg,UVM_DEFAULT)
        `uvm_field_int(tcp_flag_ack,UVM_DEFAULT)
        `uvm_field_int(tcp_flag_psh,UVM_DEFAULT)
        `uvm_field_int(tcp_flag_rst,UVM_DEFAULT)
        `uvm_field_int(tcp_flag_syn,UVM_DEFAULT)
        `uvm_field_int(tcp_flag_fin,UVM_DEFAULT)
        `uvm_field_int(tcp_window,UVM_DEFAULT)
        `uvm_field_int(tcp_chksum,UVM_DEFAULT)
        `uvm_field_int(tcp_urg_ptr,UVM_DEFAULT)
        `uvm_field_int(icmp_type,UVM_DEFAULT)
        `uvm_field_int(icmp_code,UVM_DEFAULT)
        `uvm_field_int(icmp_chksum,UVM_DEFAULT)
        `uvm_field_int(icmp_id,UVM_DEFAULT)
        `uvm_field_int(icmp_seq,UVM_DEFAULT)
        `uvm_field_int(igmp_ver,UVM_DEFAULT)
        `uvm_field_int(igmp_type,UVM_DEFAULT)
        `uvm_field_int(igmp_chksum,UVM_DEFAULT)
        `uvm_field_int(igmp_group_address,UVM_DEFAULT)
        `uvm_field_int(set_L4_chksum_zeros,UVM_DEFAULT)
        `uvm_field_int(set_udp_len,UVM_DEFAULT)
        `uvm_field_array_int(L4_header,UVM_DEFAULT)
    `uvm_object_utils_end

    constraint this_c{
        //if(L4_type==UDP) udp_len==UDP_HEADER_LENGTH+payload_len;
        udp_chksum==16'h0;
        tcp_chksum==16'h0;
        icmp_chksum==16'h0;
        set_L4_chksum_zeros==1'b0;
        set_udp_len==1'b0;
        }

    function new(string name="eth_L4_item");
        super.new(name);
    endfunction


    function int L4_header_pack(bit[7:0] pseudo_header[]);
        int L4_header_len;
        case(L4_type)
            UDP:
            begin
                L4_header_len=UDP_HEADER_LENGTH;
                L4_header=new[L4_header_len];
                if(!set_udp_len) udp_len=UDP_HEADER_LENGTH+payload_len;//when set_udp_len, assume the udp_len has been loaded.
                {L4_header[0],L4_header[1]}=udp_sport;
                {L4_header[2],L4_header[3]}=udp_dport;
                {L4_header[4],L4_header[5]}=udp_len;//8+payload_len
                {L4_header[6],L4_header[7]}=16'h0;//udp_chksum;
            end
            TCP:
            begin
                L4_header_len=TCP_HEADER_LENGTH;
                L4_header=new[L4_header_len];
                {L4_header[0],L4_header[1]}=tcp_sport;
                {L4_header[2],L4_header[3]}=tcp_dport;
                {L4_header[4],L4_header[5]}=tcp_sn[31:16];
                {L4_header[6],L4_header[7]}=tcp_sn[15:0];
                {L4_header[8],L4_header[9]}=tcp_ack[31:16];
                {L4_header[10],L4_header[11]}=tcp_ack[15:0];
                {L4_header[12],L4_header[13]}={tcp_offset,6'h00,tcp_flag_urg,tcp_flag_ack,tcp_flag_psh,tcp_flag_rst,tcp_flag_syn,tcp_flag_fin};
                {L4_header[14],L4_header[15]}=tcp_window;
                {L4_header[16],L4_header[17]}=16'h0;//tcp_chksum;
                {L4_header[18],L4_header[19]}=tcp_urg_ptr;
            end
            ICMP:
            begin
                L4_header_len=ICMP_HEADER_LENGTH;
                L4_header=new[L4_header_len];
                {L4_header[0],L4_header[1]}={icmp_type,icmp_code};//type=8,code=0 means reply request, type=0,code=0 means reply acknowledge
                {L4_header[2],L4_header[3]}=16'h0;//icmp_chksum;
                {L4_header[4],L4_header[5]}=icmp_id;
                {L4_header[6],L4_header[7]}=icmp_seq;
            end
            IGMP:
            begin
                L4_header_len=IGMP_HEADER_LENGTH;
                L4_header=new[L4_header_len];
                {L4_header[0],L4_header[1]}={igmp_ver,igmp_type,8'h0};
                {L4_header[2],L4_header[3]}=16'h0;//igmp_chksum;
                {L4_header[4],L4_header[5]}=igmp_group_address[31:16];
                {L4_header[6],L4_header[7]}=igmp_group_address[15:0];
            end
            L4_NONE:
            begin
                L4_header={};
                L4_header_len=0;
            end
        endcase
        //calculate checksum
        if(L4_type!=L4_NONE)
        begin
            if(L4_type==UDP)
            begin
                if(set_L4_chksum_zeros)
                    udp_chksum=16'h0;
                else
                    udp_chksum=cal_L4_chksum(pseudo_header);
                {L4_header[6],L4_header[7]}=udp_chksum;
                if(0)//turn on if need
                begin
                    bit[15:0] chksum_test;
                    chksum_test=cal_L4_chksum(pseudo_header);
                    $display("Layer4 Header Checksum Test: the sum=%4h",chksum_test);//chksum_test should be 16'h0000
                end
            end
            if(L4_type==TCP)
            begin
                if(set_L4_chksum_zeros)
                    tcp_chksum=16'h0;
                else
                    tcp_chksum=cal_L4_chksum(pseudo_header);
                {L4_header[16],L4_header[17]}=tcp_chksum;
            end
            if(L4_type==ICMP)
            begin
                if(set_L4_chksum_zeros)
                    icmp_chksum=16'h0;
                else
                    icmp_chksum=cal_L4_chksum(pseudo_header);
                {L4_header[2],L4_header[3]}=icmp_chksum;
            end
        end
        return L4_header_len;
    endfunction

    function bit[15:0] cal_L4_chksum(bit[7:0] pseudo_header[]);
        bit[15:0] sum;
        bit[7:0] L4_chksum_data[];
        L4_chksum_data=new[pseudo_header.size+L4_header.size+payload_len];
        L4_chksum_data={pseudo_header,L4_header,payload};
        sum=cal_chksum(L4_chksum_data);
        return sum;
    endfunction

    function void L4_header_unpack();
        bit[5:0] rsv_6b;
        if(L4_type==UDP)
        begin
            udp_sport   = {L4_header[0],L4_header[1]};
            udp_dport   = {L4_header[2],L4_header[3]};
            udp_len     = {L4_header[4],L4_header[5]};//8+payload_len
            udp_chksum  = {L4_header[6],L4_header[7]};
        end
        if(L4_type==TCP)
        begin
            tcp_sport       =   {L4_header[0],L4_header[1]};
            tcp_dport       =   {L4_header[2],L4_header[3]};
            tcp_sn[31:16]   =   {L4_header[4],L4_header[5]};
            tcp_sn[15:0]    =   {L4_header[6],L4_header[7]};
            tcp_ack[31:16]  =   {L4_header[8],L4_header[9]};
            tcp_ack[15:0]   =   {L4_header[10],L4_header[11]};
            {tcp_offset,rsv_6b,tcp_flag_urg,tcp_flag_ack,tcp_flag_psh,tcp_flag_rst,tcp_flag_syn,tcp_flag_fin}={L4_header[12],L4_header[13]};
            tcp_window      =   {L4_header[14],L4_header[15]};
            tcp_chksum      =   {L4_header[16],L4_header[17]};
            tcp_urg_ptr     =   {L4_header[18],L4_header[19]};
        end
    endfunction

    function bit[15:0] cal_chksum(bit[7:0] data[]);
        int data_len;
        bit[31:0] sum;
        data_len=data.size();//assume the array is including the 12bytes pseudo header: sip+dip+8'h00+ip_protocol(0x11 or 0x06)+udp_or_tcp_len
        if(data_len[0])
            data_len++;//padding a byte by 8'h00
        for(int i=0;i<data_len;i=i+2)
        begin
            sum += {data[i],data[i+1]};
        end
        while(sum[31:16])
            sum={16'h0,sum[31:16]} + {16'h0,sum[15:0]};
        return ~sum[15:0];
    endfunction

    function void print_L4_header();
        $write("L4 Type=%s, ",L4_type.name);
        if(L4_type==UDP) $write("UDP length=%0d, sPort=0x%4h, dPort=0x%4h, CheckSum=0x%4h\n",udp_len,udp_sport,udp_dport,udp_chksum);
        if(L4_type==TCP) $write("TCP sPort=0x%4h, dPort=0x%4h, SN=%0d, ACK=%0d, CheckSum=0x%4h\n",tcp_sport,tcp_dport,tcp_sn,tcp_ack,tcp_chksum);
    endfunction

endclass
