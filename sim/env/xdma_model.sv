class xdma_dsc_element;
    bit[63:0] src_addr;
    bit[63:0] dst_addr;
    bit[31:0] len;
    real      timestamp;
endclass

class xdma_model extends uvm_component;

    parameter   BURST_SIZE=512;
    parameter   DATA_WIDTH=128;
    parameter   AXI_ADR_WIDTH=64;
    localparam  STRB_WIDTH=DATA_WIDTH/8;

    `uvm_component_utils(xdma_model)

    virtual xdma_dsc_intf               dsc_vif;
    virtual xdma_axi_intf               axi_mst_vif;

    xdma_transaction dma_write_trans_q[$];
    xdma_transaction dma_read_req_trans_q[$];
    xdma_transaction dma_read_rsp_trans_q[$];

    xdma_dsc_element xdma_c2h_req_q[$];
    xdma_dsc_element xdma_h2c_req_q[$];

    bit host_busy;

    function new(string name, uvm_component parent);
        super.new(name,parent);
    endfunction
    
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if(!uvm_config_db #(virtual xdma_dsc_intf)::get(this,"","dsc_vif",dsc_vif))
            `uvm_fatal("Get Interface","Getting XDMA Descriptor Bypass Interface Failure")
        if(!uvm_config_db #(virtual xdma_axi_intf)::get(this,"","axi_mst_vif",axi_mst_vif))
            `uvm_fatal("Get Interface","Getting XDMA AXI Interface Failure")
    endfunction

    task run_phase(uvm_phase phase);
        fork
            get_h2c_dsc();
            get_c2h_dsc();
            xdma_read();
            xdma_write();
        join
    endtask

    `include "xdma_axi_bfm.sv"

    task get_c2h_dsc();
        while(1)
        begin
            @(negedge dsc_vif.clk);
            if(dsc_vif.c2h_load & dsc_vif.c2h_ready)
            begin
                xdma_dsc_element dsc;
                dsc=new();
                dsc.dst_addr=dsc_vif.c2h_dst_addr;
                dsc.src_addr=dsc_vif.c2h_src_addr;
                dsc.len     =dsc_vif.c2h_len;
                dsc.timestamp=$realtime;
                if(dsc.len==0)
                    `uvm_error("XDMA MODEL","XDMA get a C2H Request with Length=0")
                xdma_c2h_req_q.push_back(dsc);
            end
        end
    endtask

    task get_h2c_dsc();
        while(1)
        begin
            @(negedge dsc_vif.clk);
            if(dsc_vif.h2c_load)
            begin
                xdma_dsc_element dsc;
                dsc=new();
                dsc.dst_addr=dsc_vif.h2c_dst_addr;
                dsc.src_addr=dsc_vif.h2c_src_addr;
                dsc.len     =dsc_vif.h2c_len;
                dsc.timestamp=$realtime;
                if(dsc.len==0)
                    `uvm_error("XDMA MODEL","XDMA get a H2C Request with Length=0")
                xdma_h2c_req_q.push_back(dsc);
            end
        end
    endtask

    task xdma_read();
        while(1)
        begin
            bit[63:0] c2h_dst_addr;
            bit[63:0] c2h_src_addr;
            bit[27:0] c2h_len;
            xdma_transaction dma_tr;
            xdma_dsc_element dsc;
            while(xdma_c2h_req_q.size==0 || host_busy==1)
            begin
                #10ns;
            end
            dsc=xdma_c2h_req_q.pop_front();
            c2h_len=dsc.len;
            c2h_dst_addr=dsc.dst_addr;
            c2h_src_addr=dsc.src_addr;
            //$display("XDMA Model: AXI Read Request: Length=%0d, src-address=%h, dst-address=%h",c2h_len,c2h_src_addr,c2h_dst_addr);
            dma_tr=new();
            dma_tr.address=c2h_dst_addr;
            dma_tr.len=c2h_len;
            begin
                real gap,delay;
                void'(std::randomize(delay)with{delay inside{[100.0:1000.0]};});
                while(gap<delay)
                begin
                    #1ns;
                    gap=$realtime-dsc.timestamp;
                end
            end
            //xdma_read
            axi_trans_read(c2h_src_addr,c2h_len,dma_tr.data);
            @(posedge dsc_vif.clk);
            #1ps;
            dsc_vif.c2h_sts=8'h08;
            @(posedge dsc_vif.clk);
            #1ps;
            dsc_vif.c2h_sts=8'h00;
            //$display("XDMA Model: DMA Write OK. Length=%0d, the address=%h",c2h_len,c2h_dst_addr);
            dma_write_trans_q.push_back(dma_tr);
        end
    endtask

    task xdma_write();
        while(1)
        begin
            xdma_transaction dma_rd_req;
            xdma_transaction dma_rd_rsp;
            xdma_dsc_element dsc;
            bit[63:0] h2c_src_addr;
            bit[63:0] h2c_dst_addr;
            bit[27:0] h2c_len;
            while(xdma_h2c_req_q.size==0 || host_busy==1)
            begin
                #10ns;
            end
            dsc=xdma_h2c_req_q.pop_front();
            h2c_len=dsc.len;
            h2c_src_addr=dsc.src_addr;
            h2c_dst_addr=dsc.dst_addr;
            dma_rd_req=new();
            dma_rd_req.len=h2c_len;
            dma_rd_req.address=h2c_src_addr;
            dma_rd_req.data=new[h2c_len];
            dma_read_req_trans_q.push_back(dma_rd_req);
            wait(dma_read_rsp_trans_q.size>0);
            dma_rd_rsp=dma_read_rsp_trans_q.pop_front();
            begin
                real gap,delay;
                void'(std::randomize(delay)with{delay inside{[100.0:1000.0]};});
                while(gap<delay)
                begin
                    #1ns;
                    gap=$realtime-dsc.timestamp;
                end
            end
            //xdma_write
            axi_trans_write(h2c_src_addr,h2c_dst_addr,dma_rd_rsp.data);
            @(posedge dsc_vif.clk);
            #1ps;
            dsc_vif.h2c_sts=8'h08;
            @(posedge dsc_vif.clk);
            #1ps;
            dsc_vif.h2c_sts=8'h00;
        end
    endtask


endclass
