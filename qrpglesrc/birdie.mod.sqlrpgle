**free
ctl-opt nomain;

/include "/home/CLV/birdie/qcpylesrc/birdie_h.rpgle"

// 
// BIRDIE_getFileInfo : Retrieves information from library/file indicated into fileDS structure.
//
dcl-proc BIRDIE_getFileInfo export;
    dcl-pi *n like(error_t);
        library char(10) const;
        file char(10) const;
        fileDS likeds(file_t) dim(100) options(*varsize);
        numfields zoned(3);
    end-pi;
    dcl-s error like(error_t);
    dcl-s maxRows zoned(5);
    dcl-s file_p like(file);
    dcl-s library_p like(library);

    monitor;

        library_p = %upper(library);
        file_p = %upper(file);
        clear fileDS;
        numfields = 0;

        exec sql
            declare c1 cursor for
                select  system_column_name , 
                        column_name , 
                        data_type, length, 
                        coalesce(numeric_scale, 0),
                        coalesce(column_text,' '),
                        coalesce(column_heading, ' ')
                from qsys2.syscolumns
                where system_table_name = :file_p and
                      system_table_schema = :library_p;
        exec sql
            open c1;

        maxRows = 100;
        exec sql
            fetch c1 for :maxRows rows into :fileDS;

        exec sql
            get diagnostics 
                :numfields = row_count;

        exec sql
            close c1;
    on-error;
        error = 'S';
        return error;
    endmon;

    if numfields <= 0;
        error = 'S';
    endif;
    
    return error;
        
end-proc;

// 
// BIRDIE_createTemplate : Creates template for the structure of the file in fileDS.
//
dcl-proc BIRDIE_createTemplate export;
    dcl-pi *n like(error_t);
        name varchar(50) const;
        fileDS likeds(file_t) dim(100) options(*varsize);
        numfields zoned(3);
        linesDS likeds(lines_t) dim(1000) options(*varsize);
        numlines zoned(5);
    end-pi;
    dcl-c TAB '   ';
    dcl-s line zoned(5);
    dcl-s error like(error_t);

    monitor;

    numlines = 0;

    linesDS(1).line = 'dcl-ds ' + %lower(name) +'_t qualified template;';
    linesDS(numfields + 2).line = 'end-ds;';
    numlines += 2;

    for line = 1 to numfields;
        numlines += 1;

        // Name of the field
        if fileDS(line).field <> *blanks;
            linesDS(line + 1).line = TAB + %lower(fileDS(line).field);
        else;
            linesDS(line + 1).line = TAB + %lower(fileDS(line).field_short);
        endif;
        // Type
        select;
        when fileDS(line).type = 'CHAR';
            linesDS(line + 1).line += ' char(';
        when fileDS(line).type = 'NUMERIC';
            linesDS(line + 1).line += ' zoned(';
        // ??????
        endsl;
        // Length
        linesDS(line + 1).line += %trim(%editc(fileDS(line).length:'Z'));
        if fileDS(line).numeric_scale = 0;
            linesDS(line + 1).line += ');';
        else;
            linesDS(line + 1).line += ':' + 
            %trim(%editc(fileDS(line).numeric_scale:'Z')) + ');';
        endif;        

    endfor;
    on-error;
        error = 'S';
    endmon;

    return error;

end-proc;

// 
// BIRDIE_addLine : Adds line to linesDS
//
dcl-proc BIRDIE_addLine;
    dcl-pi *n;
        line like(line_t) const;
        linesDS likeds(lines_t) dim(1000) options(*varsize);
        numlines zoned(5);
    end-pi;
    numlines += 1;

    linesDS(numlines).line = line;

end-proc;

// 
// BIRDIE_createFunctionAdd : Creates procedure that adds record to the file
//
dcl-proc BIRDIE_createFunctionAdd;
    dcl-pi *n like(error_t);
        name varchar(50) const;
        type char(1) const;
        fileDS likeds(file_t) dim(100) options(*varsize);
        numfields zoned(3);
        linesDS likeds(lines_t) dim(1000) options(*varsize);
        numlines zoned(5);
    end-pi;
    dcl-c TAB '   ';
    dcl-s a zoned(5);
    dcl-s line like(line_t);
    dcl-s error like(error_t);

    monitor;

    numlines = 0;

    select;
    // Prototype
    when type = 'P';
        BIRDIE_addLine(*blanks:linesDS:numlines);
        line = 'dcl-pr ' + %upper(name) + '_Add char(1);';
        BIRDIE_addLine(line:linesDS:numlines);
        line = TAB + %lower(name) + ' likeds(' + %lower(name) + '_t);';
        BIRDIE_addLine(line:linesDS:numlines);
        BIRDIE_addLine('end-pr;':linesDS:numlines);

    // Procedure
    when type = 'R';
        BIRDIE_addLine(*blanks:linesDS:numlines);
        line = 'dcl-proc ' + %upper(name) + '_Add export;';
        BIRDIE_addLine(line:linesDS:numlines);
        BIRDIE_addLine(*blanks:linesDS:numlines);
        line = TAB + 'dcl-pi *n char(1);';
        BIRDIE_addLine(line:linesDS:numlines);
        line = TAB + TAB + %lower(name) + ' likeds(' + %lower(name) + '_t) const;';
        BIRDIE_addLine(line:linesDS:numlines);
        line = TAB + 'end-pi;';
        BIRDIE_addLine(line:linesDS:numlines);
        BIRDIE_addLine(*blanks:linesDS:numlines);
        line = TAB + 'dcl-s error char(1) inz(" ");';
        BIRDIE_addLine(line:linesDS:numlines);
        BIRDIE_addLine(*blanks:linesDS:numlines);
        line = TAB + 'exec sql';
        BIRDIE_addLine(line:linesDS:numlines);
        line = TAB + TAB + 'insert into ' + name;
        BIRDIE_addLine(line:linesDS:numlines);
        line = TAB + TAB + TAB + 'values (';
        BIRDIE_addLine(line:linesDS:numlines);
        // Add values from structure
        for a = 1 to numfields;
            line = TAB + TAB + TAB + ':' + name + '.' + 
            fileDS(a).field_short + ' , ';
            BIRDIE_addLine(line:linesDS:numlines);    
        endfor;
        line = TAB + TAB + ');';
        BIRDIE_addLine(line:linesDS:numlines);
        BIRDIE_addLine(*blanks:linesDS:numlines);        
        line = TAB + 'return error;';
        BIRDIE_addLine(line:linesDS:numlines);        
        BIRDIE_addLine(*blanks:linesDS:numlines);        
        line = 'end-proc;';
        BIRDIE_addLine(line:linesDS:numlines);
    endsl;
    on-error;
        error = 'S';
    endmon;

    return error;

end-proc;

// 
// BIRDIE_createFunction : Creates function/procedure
//
dcl-proc BIRDIE_createFunction export;
    dcl-pi *n like(error_t);
        code zoned(2) const;
        type char(1) const;
        name varchar(50) const;
        fileDS likeds(file_t) dim(100) options(*varsize);
        numfields zoned(3);
        linesDS likeds(lines_t) dim(1000) options(*varsize);
        numlines zoned(5);
    end-pi;
    dcl-s error like(error_t);

    select;
    // 1=Add record to file
    when code = 1;        
        error = BIRDIE_createFunctionAdd(name:type:fileDS:numfields:linesDS:numlines);
    endsl;

    return error;

end-proc;

// 
// BIRDIE_createSRCPFmember : Creates member for source physical file (if doesnt exists)
//
dcl-proc BIRDIE_createSRCPFmember;
    dcl-pi *n like(error_t);
        file char(21) const;
        member char(10) const;
        text char(50) const;
        type char(10) const;
    end-pi;
    dcl-s error like(error_t);
    dcl-s cmd varchar(100);

    monitor;
        cmd = 'ADDPFM FILE(' + %trim(file) + ') MBR(' + %trim(member) + ') TEXT(''' +
        %trim(text) + ''') +
        SRCTYPE(' + %trim(type) + ')';

        exec sql
           call qsys2.qcmdexc(:cmd);
    on-error;
        error = 'S';
        return error;
    endmon;

    return error;

end-proc;

// 
// BIRDIE_createALIAStomember : Creates alias to member for source physical file 
// (first it removes it if exists)
//
dcl-proc BIRDIE_createALIAStomember;
    dcl-pi *n like(error_t);
        file char(21) const;
        member char(10) const;
    end-pi;
    dcl-s stm1 varchar(100);
    dcl-s error like(error_t);

    monitor;

        exec sql
            DROP ALIAS QTEMP.SRCBIRDIE;

        stm1 = 'CREATE ALIAS QTEMP.SRCBIRDIE FOR ' + %trim(file) + '(' +
            %trim(member) + ')';

        exec sql
            prepare salias from :stm1;
    
        exec sql
            execute salias;
    on-error;
        error = 'S';
        return error;
    endmon;

    return error;

end-proc;

// 
// BIRDIE_removesALIAStomember : Removes alias to member for source physical file 
//
dcl-proc BIRDIE_removesALIAStomember;
    dcl-pi *n like(error_t);
    end-pi;
    dcl-s error like(error_t);

    monitor;
        exec sql
            DROP ALIAS QTEMP.SRCBIRDIE;
    on-error;
        error = 'S';
        return error;
    endmon;

    return error;
end-proc;

// 
// BIRDIE_insertIntoTempFile : Insert lines into temp file
//
dcl-proc BIRDIE_insertIntoTempFile;
    dcl-pi *n like(error_t);
        lineDS likeds(lines_t) dim(1000) options(*varsize);
        numlines zoned(5);
    end-pi;

    dcl-s statement varchar(100);
    dcl-s z int(10);
    dcl-s error like(error_t);
    dcl-s linetoadd like(line_t);

    monitor;
        statement = 'INSERT INTO QTEMP.SRCBIRDIE VALUES ( ?, 0, ? )';

        exec sql
            prepare sinsert from :statement;

        for z = 1 to numlines;
            linetoadd = lineDS(z).line;

            exec sql
                execute sinsert using :z , :linetoadd;

        endfor;
    on-error;
        error = 'S';
        return error;
    endmon;

    return error;

end-proc;

// 
// BIRDIE_addLinestoSource : Add lines to indicated source
//
dcl-proc BIRDIE_addLinestoSource export;
    dcl-pi *n like(error_t);
        library char(10) const;
        srcpf char(10) const;
        member char(10) const;
        type char(10) const;
        text char(50) const;
        lineDS likeds(lines_t) dim(1000) options(*varsize);
        numlines zoned(5);
    end-pi;

    dcl-s file char(21);
    dcl-s filedot char(21);
    dcl-s num1 int(10);
    dcl-s cmd varchar(100);
    dcl-s stm2 varchar(100);
    dcl-s line1 varchar(200);
    dcl-s error like(error_t);

    // Trying to create the source member
    file = %trim(library) + '/' + %trim(srcpf);
    filedot = %trim(library) + '.' + %trim(srcpf);

    error = BIRDIE_createSRCPFmember(file:member:text:type);
    if error <> *blanks;
        return error;
    endif;

    error = BIRDIE_createALIAStomember(filedot:member);
    if error <> *blanks;
        return error;
    endif;

    error = BIRDIE_insertIntoTempFile(lineDS:numlines);
    if error <> *blanks;
        return error;
    endif;

    error = BIRDIE_removesALIAStomember();
    if error <> *blanks;
        return error;
    endif;

    return error;

end-proc;

// 
// BIRDIE_addFirstLinesPrototype : Add first lines to prototype source
//
dcl-proc BIRDIE_addFirstLinesPrototype;
    dcl-pi *n like(error_t);
        library char(10) const;
        srcpf char(10) const;
        member char(10) const;
        type char(10) const;
        text char(50) const;
    end-pi;
    dcl-s error like(error_t);
    dcl-s file char(21);
    dcl-s filedot char(21);
    dcl-s num2 int(10);
    dcl-s cmd varchar(100);
    dcl-s stm3 varchar(100);
    dcl-s line2 like(line_t);
    dcl-ds linesDS likeds(lines_t) dim(*auto:100);
    dcl-s numlines zoned(5);

    monitor;
        %elem(linesDS) = 0;

        linesDS(1).line = '**free';
        linesDS(2).line = *blanks;
        numlines = 2;

        // Trying to create the source member
        file = %trim(library) + '/' + %trim(srcpf);
        filedot = %trim(library) + '.' + %trim(srcpf);

        error = BIRDIE_createSRCPFmember(file:member:text:type);
        if error <> *blanks;
            return error;
        endif;

        error = BIRDIE_createALIAStomember(filedot:member);
        if error <> *blanks;
            return error;
        endif;

        error = BIRDIE_insertIntoTempFile(linesDS:numlines);
        if error <> *blanks;
            return error;
        endif;

        error = BIRDIE_removesALIAStomember();
        if error <> *blanks;
            return error;
        endif;

    on-error;
        error = 'S';
        return error;
    endmon;

    return error;

end-proc;

// 
// BIRDIE_addFirstLinesProcedure : Add first lines to procedure source
//
dcl-proc BIRDIE_addFirstLinesProcedure;
    dcl-pi *n like(error_t);
        library char(10) const;
        srcpf char(10) const;
        member char(10) const;
        type char(10) const;
        text char(50) const;
    end-pi;
    dcl-s error like(error_t);
    dcl-s file char(21);
    dcl-s filedot char(21);
    dcl-s num3 int(10);
    dcl-s cmd varchar(100);
    dcl-s line3 like(line_t);
    dcl-ds linesDS likeds(lines_t) dim(*auto:100);
    dcl-s numlines zoned(5);

    monitor;
        %elem(linesDS) = 0;

        linesDS(1).line = '**free';
        linesDS(2).line = 'ctl-opt nomain;';
        linesDS(3).line = *blanks;
        linesDS(4).line = '/copy qcpylesrc,' + %trim(member) + '_h';
        linesDS(5).line = *blanks;
        numlines = 5;

        // Trying to create the source member
        file = %trim(library) + '/' + %trim(srcpf);
        filedot = %trim(library) + '.' + %trim(srcpf);

        error = BIRDIE_createSRCPFmember(file:member:text:type);
        if error <> *blanks;
            return error;
        endif;

        error = BIRDIE_createALIAStomember(filedot:member);
        if error <> *blanks;
            return error;
        endif;

        error = BIRDIE_insertIntoTempFile(linesDS:numlines);
        if error <> *blanks;
            return error;
        endif;

        error = BIRDIE_removesALIAStomember();
        if error <> *blanks;
            return error;
        endif;

    on-error;
        error = 'S';
        return error;
    endmon;

    return error;

end-proc;

// 
// BIRDIE_createSrcSRVPGM : Creates sources for SRVPGM
//
dcl-proc BIRDIE_createSrcSRVPGM export;
    dcl-pi *n like(error_t);
        library char(10) const;
        file char(10) const;
    end-pi;
    dcl-ds fileDS likeds(file_t) dim(*auto:100);
    dcl-ds templateDS likeds(lines_t) dim(*auto:100);
    dcl-ds protoDS likeds(lines_t) dim(*auto:100);
    dcl-ds procedureDS likeds(lines_t) dim(*auto:100);
    dcl-s numfields zoned(3);
    dcl-s linestemplate zoned(5);
    dcl-s linesproto zoned(5);
    dcl-s linesprocedure zoned(5);
    dcl-s name char(10);
    dcl-s fileh char(10);
    dcl-s error like(error_t);

    monitor;

        name = %lower(file);
        if %len(%trim(file)) > 8;
            error = 'S';
            return error;
        endif;
        fileh = %trim(file) + '_H';

        // Retrieves information of the fields of the physical file
        %elem(fileDS) = 0;
        numfields = 0;
        error = BIRDIE_getFileInfo(library:file:fileDS:numfields);
        if error <> *blanks;
            return error;
        endif;
        %elem(fileDS:*keep) = numfields;

        // Creates template for data type (structure of the file)
        %elem(templateDS) = 0;
        linestemplate = 0;
        error = BIRDIE_createTemplate(name:fileDS:numfields:templateDS:linestemplate);
        if error <> *blanks;
            return error;
        endif;
        %elem(templateDS:*keep) = linestemplate;

        // Creates prototypes:
        // Adds first lines to prototype source
        error = BIRDIE_addFirstLinesPrototype(library:'QCPYLESRC':fileh:'RPGLE':'Headers for ' + %upper(file));
        if error <> *blanks;
            return error;
        endif;

        // Adds prototypes to QCPYLESRC
        // number "1" (add), "P" (prototype) into protoDS
        %elem(protoDS) = 0;
        linesproto = 0;
        error = BIRDIE_createFunction(1:'P':name:fileDS:numfields:protoDS:linesproto);
        if error <> *blanks;
            return error;
        endif;
        %elem(protoDS:*keep) = linesproto;    
        error = BIRDIE_addLinestoSource(library:'QCPYLESRC':fileh:'RPGLE':'Headers for ' + %upper(file):protoDS:linesproto);
        if error <> *blanks;
            return error;
        endif;
        // .... more prototypes.....


        // Creates procedures:
        // Adds first lines to procedures source
        error = BIRDIE_addFirstLinesProcedure(library:'QRPGLERC':file:'RPGLE':'Procedures for ' + %upper(file));
        if error <> *blanks;
            return error;
        endif;

        // Adds procedures to QRPGLESRC
        // number "1" (add), "R" (procedure) into procedureDS
        %elem(procedureDS) = 0;
        linesprocedure = 0; 
        error = BIRDIE_createFunction(1:'R':name:fileDS:numfields:procedureDS:linesprocedure);
        if error <> *blanks;
            return error;
        endif;
        %elem(procedureDS:*keep) = linesprocedure; 
        error = BIRDIE_addLinestoSource(library:'QRPGLESRC':fileh:'RPGLE':'Procedures for ' + %upper(file):procedureDS:linesprocedure);
        if error <> *blanks;
            return error;
        endif;
        // .... more prototypes.....


    on-error;
        error = 'S';
        return error;
    endmon;

    return error;

end-proc;
