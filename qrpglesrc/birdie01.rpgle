**free
ctl-opt main(main) dftactgrp(*no) actgrp(*new)
bnddir('CLV1/BIRDIE');

/include "/home/CLV/birdie/qcpylesrc/birdie_h.rpgle"

dcl-proc main;
    dcl-pi *n;
        library char(10);
        file char(10);
    end-pi;
    dcl-ds fileDS likeds(file_t) dim(*auto:100);
    dcl-ds linesDS likeds(lines_t) dim(*auto:1000);
    dcl-s numfields zoned(3);
    dcl-s numlines zoned(5);

    BIRDIE_getFileInfo(library:file:fileDS:numfields);
    if numfields <= 0;
        snd-msg 'No field found';
    endif;
    %elem(fileDS:*keep) = numfields;

    BIRDIE_createTemplate('products2':fileDS:numfields:linesDS:numlines);

    BIRDIE_createFunction(1:'P':'products2':fileDS:numfields:linesDS:numlines);

    BIRDIE_addLinestoSource('CLV1':'QRPGLESRC':'TEST_1':'RPGLE':'PRUEBA':linesDS:numlines);

    BIRDIE_createFunction(1:'R':'products2':fileDS:numfields:linesDS:numlines);

    
        
end-proc;

