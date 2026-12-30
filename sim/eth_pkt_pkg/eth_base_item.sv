class eth_base_item extends uvm_sequence_item;

    rand bit[7:0]   payload[];
    rand bit[31:0]  payload_len;

    `uvm_object_utils_begin(eth_base_item)
        `uvm_field_array_int(payload,UVM_DEFAULT)
        `uvm_field_int(payload_len,UVM_DEFAULT)
    `uvm_object_utils_end


    function new(string name="eth_base_item");
        super.new(name);
    endfunction

    function void print_payload();
        $display("The payload length=%0d, the content is:",payload_len);
        for(int i=0;i<payload_len;i++)
        begin
            $write("%2h ", payload[i]);
            if((i+1)==payload_len || (i+1)%16==0)
                $write("\n");
        end
    endfunction
endclass
