**free
ctl-opt nomain;

/include "/home/CLV/birdie/qcpylesrc/birdie_h.rpgle"

// 
// BIRDIE_getFileInfo : Retrieves information from library/file indicated into fileDS structure.
//
dcl-proc BIRDIE_getFileInfo export;
    dcl-pi *n;
        library char(10) const;
        file char(10) const;
        fileDS likeds(file_t) dim(100) options(*varsize);
        numfields zoned(3);
    end-pi;

    dcl-s maxRows zoned(5);
    dcl-s file_p like(file);
    dcl-s library_p like(library);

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
        
end-proc;

// 
// BIRDIE_createTemplate : Creates template for the structure of the file in fileDS.
//
dcl-proc BIRDIE_createTemplate export;
    dcl-pi *n;
        name varchar(50) const;
        fileDS likeds(file_t) dim(100) options(*varsize);
        numfields zoned(3);
        linesDS likeds(lines_t) dim(1000) options(*varsize);
        numlines zoned(5);
    end-pi;
    dcl-c TAB '   ';
    dcl-s line zoned(5);

    numlines = 0;

    linesDS(1).line = 'dcl-ds ' + %lower(name) + ' qualified template;';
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
    dcl-pi *n;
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

    numlines = 0;

    select;
    // Prototype
    when type = 'P';
        BIRDIE_addLine('**free':linesDS:numlines);
        BIRDIE_addLine(*blanks:linesDS:numlines);
        line = 'dcl-pr ' + %upper(name) + '_Add char(1);';
        BIRDIE_addLine(line:linesDS:numlines);
        line = TAB + %lower(name) + ' likeds(' + %lower(name) + '_t);';
        BIRDIE_addLine(line:linesDS:numlines);
        BIRDIE_addLine('end-pr;':linesDS:numlines);

    // Procedure
    when type = 'R';
        BIRDIE_addLine('**free':linesDS:numlines);
        BIRDIE_addLine('ctl-opt nomain;':linesDS:numlines);
        BIRDIE_addLine(*blanks:linesDS:numlines);
        line = '/copy qcpylesrc,' + %lower(name) + '_h';
        BIRDIE_addLine(line:linesDS:numlines);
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

end-proc;

// 
// BIRDIE_createFunction : Creates function/procedure
//
dcl-proc BIRDIE_createFunction export;
    dcl-pi *n;
        code zoned(2) const;
        type char(1) const;
        name varchar(50) const;
        fileDS likeds(file_t) dim(100) options(*varsize);
        numfields zoned(3);
        linesDS likeds(lines_t) dim(1000) options(*varsize);
        numlines zoned(5);
    end-pi;

    select;
    // 1=Add record to file
    when code = 1;        
        BIRDIE_createFunctionAdd(name:type:fileDS:numfields:linesDS:numlines);
    endsl;

end-proc;

// 
// BIRDIE_createSRCPFmember : Creates member for source physical file (if doesnt exists)
//
dcl-proc BIRDIE_createSRCPFmember;
    dcl-pi *n;
        file char(21) const;
        member char(10) const;
        text char(50) const;
        type char(10) const;
    end-pi;

    dcl-s cmd varchar(100);

    cmd = 'ADDPFM FILE(' + %trim(file) + ') MBR(' + %trim(member) + ') TEXT(''' +
    %trim(text) + ''') +
    SRCTYPE(' + %trim(type) + ')';

    exec sql
       call qsys2.qcmdexc(:cmd);

end-proc;

// 
// BIRDIE_createALIAStomember : Creates alias to member for source physical file 
// (first it removes it if exists)
//
dcl-proc BIRDIE_createALIAStomember;
    dcl-pi *n;
        file char(21) const;
        member char(10) const;
    end-pi;
    dcl-s stm varchar(100);

    exec sql
        DROP ALIAS QTEMP.SRCBIRDIE;

    stm = 'CREATE ALIAS QTEMP.SRCBIRDIE FOR ' + %trim(file) + '(' +
       %trim(member) + ')';

    exec sql
        prepare salias from :stm;
    
    exec sql
        execute salias;

end-proc;

// 
// BIRDIE_removesALIAStomember : Removes alias to member for source physical file 
//
dcl-proc BIRDIE_removesALIAStomember;

    exec sql
        DROP ALIAS QTEMP.SRCBIRDIE;

end-proc;

// 
// BIRDIE_addLinestoSource : Add lines to indicated source
//
dcl-proc BIRDIE_addLinestoSource export;
    dcl-pi *n;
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
    dcl-s num int(10);
    dcl-s cmd varchar(100);
    dcl-s stm varchar(100);
    dcl-s line varchar(200);

    // Trying to create the source member
    file = %trim(library) + '/' + %trim(srcpf);
    filedot = %trim(library) + '.' + %trim(srcpf);

    BIRDIE_createSRCPFmember(file:member:text:type);

    BIRDIE_createALIAStomember(filedot:member);

    stm = 'INSERT INTO QTEMP.SRCBIRDIE VALUES ( ?, 0, ? )';

    exec sql
        prepare s1 from :stm;

    for num = 1 to numlines;
        line = lineDS(num).line;
        exec sql
            execute s1 using :num , :line;

    endfor;

    BIRDIE_removesALIAStomember();

end-proc;

