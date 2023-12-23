**free
ctl-opt main(main) dftactgrp(*no) actgrp(*new)
bnddir('CLV1/BIRDIE');

/include "/home/CLV/birdie/qcpylesrc/birdie_h.rpgle"

dcl-proc main;
    dcl-pi main;
        library char(10);
        file char(10);
    end-pi;
    dcl-s error like(error_t);

    error = BIRDIE_createSrcSRVPGM(library:file:'Y':'QCPYLESRC':'QRPGLESRC':'QSRVSRC');
    if error;
        snd-msg 'Error creating SRVPGM sources';
    endif;

end-proc;

