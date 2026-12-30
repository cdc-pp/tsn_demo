for /d %%d in (*) do (
	pushd "%%d" &&(
		call :delete_silent
		popd
	)
)
:delete_silent
rmdir /S /Q  work
del *.log
del *.vstf
del transcript
del vsim.wlf
del frame_ecc_out_e2.txt
del frame_rbt_out_e2.txt
goto :eof