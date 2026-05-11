class vs_agent extends uvm_component;

    vs_sequencer sequencer;
    vs_driver driver;

    `uvm_component_utils(vs_agent)

    function new(string name = "vs_agent", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        sequencer = vs_sequencer::type_id::create("sequencer", this);
        driver = vs_driver::type_id::create("driver", this);
    endfunction

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        driver.seq_item_port.connect(sequencer.seq_item_export);
    endfunction

endclass
