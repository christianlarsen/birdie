**free
ctl-opt main(main) dftactgrp(*no) actgrp(*caller)
bnddir('CLV1/BIRDIE');

/include "/home/CLV/birdie/qcpylesrc/birdie_h.rpgle"

dcl-proc main;
    dcl-pi *n;
        library char(10);
        file char(10);
    end-pi;
    dcl-ds fileDS likeds(file_t) dim(100);

    birdie(library:file:fileDS);

        
end-proc;

