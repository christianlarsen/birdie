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
    dcl-ds linesDSx likeds(lines_t) dim(*auto:1000);
    dcl-s numfields zoned(3);
    dcl-s numlines zoned(5);
    dcl-s numlinesx zoned(5);
    dcl-s z zoned(5);

    // Retrieves information of the fields of the file
    BIRDIE_getFileInfo(library:file:fileDS:numfields);
    if numfields <= 0;
        snd-msg 'No field found';
        return;
    endif;
    %elem(fileDS:*keep) = numfields;

    // Creates template for data type (structure of the file)
    %elem(linesDS) = 0;
    numlines = 0;
    BIRDIE_createTemplate('products2':fileDS:numfields:linesDS:numlines);
    %elem(linesDS:*keep) = numlines;

    // Adds lines to linesDSx structure
    %elem(linesDSx) = 0;
    numlinesx = 0;
    for z = 1 to numlines;
        numlinesx += 1;
        linesDSx(numlinesx).line = linesDS(z).line;
    endfor;

    // Creates prototype, number "1" (add), "P" (prototype) into linesDS
    // using file structure in fileDS
    %elem(linesDS) = 0;
    numlines = 0;
    BIRDIE_createFunction(1:'P':'products2':fileDS:numfields:linesDS:numlines);
    %elem(linesDS:*keep) = numlines;

    // Adds lines to linesDSx structure
    for z = 1 to numlines;
        numlinesx += 1;
        linesDSx(numlinesx).line = linesDS(z).line;
    endfor;

    %elem(linesDS) = 0;
    linesDS(1).line = '**free';
    linesDS(2).line = *blanks;
    numlines = 2;

    BIRDIE_addLinestoSource('CLV1':'QCPYLESRC':'PRODUCTS_H':'RPGLE':'Headers for PRODUCTS':linesDS:numlines);
    BIRDIE_addLinestoSource('CLV1':'QCPYLESRC':'PRODUCTS_H':'RPGLE':'Headers for PRODUCTS':linesDSx:numlinesx);

    %elem(linesDSx) = 0;
    numlinesx = 0;
    BIRDIE_createFunction(1:'R':'products2':fileDS:numfields:linesDSx:numlinesx);
    %elem(linesDSx:*keep) = numlinesx;

    %elem(linesDS) = 0;
    linesDS(1).line = '**free';
    linesDS(2).line = 'ctl-opt nomain;';
    linesDS(3).line = *blanks;
    linesDS(4).line = '/copy qcpylesrc,products_h';
    linesDS(5).line = *blanks;
    numlines = 5;

    BIRDIE_addLinestoSource('CLV1':'QRPGLESRC':'PRODUCTS':'RPGLE':'Functions for PRODUCTS':linesDS:numlines);
    BIRDIE_addLinestoSource('CLV1':'QRPGLESRC':'PRODUCTS':'RPGLE':'Functions for PRODUCTS':linesDSx:numlinesx);
    
        
end-proc;

