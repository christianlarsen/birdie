**free
ctl-opt main(birdie);

/include "qcpylesrc/birdie_h.rpgle"

dcl-proc birdie;
    dcl-pi birdie;
        library char(10) const;
        file char(10) const;
        replace char(4) const options(*nopass);
    end-pi;
    dcl-s error like(ERROR_t);
    dcl-s msg like(MESSAGE_t);
    dcl-s replace_p char(4) inz('*NO');

    // By default, existing sources are never overwritten
    if %parms >= %parmnum(replace);
        replace_p = %upper(replace);
    endif;

    error = BIRDIE_createSrcSRVPGM(library:file:'Y':replace_p:msg:'QCPYLESRC':'QRPGLESRC':'QSRVSRC');

    if error;
        snd-msg msg %target(*self:2);
    else;
        snd-msg 'SRVPGM created.' %target(*self:2);
    endif;

end-proc;
