class vs_sequencer extends uvm_sequencer #(vs_frame_item);

    `uvm_component_utils(vs_sequencer)

    function new(string name = "vs_sequencer", uvm_component parent = null);
        super.new(name, parent);
    endfunction

endclass
