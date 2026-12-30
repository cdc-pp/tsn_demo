interface req_if;
	logic			tvalid	;
	logic	[15:0]	tdata	;
	logic			tlast	;
	logic			tready	;
	modport sink(
		input		tvalid	,
		input		tdata	,
		input		tlast	,
		output		tready
	);
	modport source(
		output		tvalid	,
		output		tdata	,
		output		tlast	,
		input		tready
	);
endinterface //req_interface