**free
ctl-opt main(birdie) dftactgrp(*no) actgrp(*new)
bnddir('CLV1/BIRDIE');

/include "/home/CLV/birdie/qcpylesrc/birdie_h.rpgle"

dcl-proc birdie;
    dcl-pi birdie;
        library char(10);
        file char(10); 
    end-pi;
    dcl-s error like(ERROR_t);

    error = BIRDIE_createSrcSRVPGM(library:file:'Y':'QCPYLESRC':'QRPGLESRC':'QSRVSRC');
    // If some error occurs, send message to job log.
    if error;
        snd-msg 'Error creating SRVPGM.' %target(*self:2);
    else;
        snd-msg 'SRVPGM created.' %target(*self:2);
    endif;

end-proc;

