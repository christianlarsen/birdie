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

    numlines = 0;

    select;
    // Prototype
    when type = 'P';

        linesDS(1).line = 'dcl-pr ' + %upper(name) + '_Add char(1);';
        linesDS(2).line = TAB + %lower(name) + ' likeds(' + %lower(name) + '_t);';        
        linesDS(3).line = 'end-pr;';

        numlines = 3;

    // Procedure
    when type = 'R';
    
        linesDS(1).line = 'dcl-proc ' + %upper(name) + '_Add export;';
        linesDS(2).line = *blanks;
        linesDS(3).line = TAB + 'dcl-pi *n char(1);';
        linesDS(4).line = TAB + TAB + %lower(name) + ' likeds(' + %lower(name) + '_t) const;';
        linesDS(5).line = TAB + 'end-pi;';
        linesDS(6).line = *blanks;
        linesDS(7).line = TAB + 'dcl-s error char(1) inz(" ");';
        linesDS(8).line = *blanks;
        linesDS(9).line = TAB + 'exec sql';
        linesDS(10).line = TAB + TAB + 'insert into ' + name;
        linesDS(11).line = TAB + TAB + TAB + 'values (';
        // Add values from structure
        for a = 1 to numfields;
            linesDS(11 + a).line = TAB + TAB + TAB + ':' + name + '.' + 
            fileDS(a).field_short + ' , ';
        endfor;
        linesDS(12 + numfields).line = TAB + TAB + ');';
        linesDS(13 + numfields).line = *blanks;
        linesDS(14 + numfields).line = TAB + 'return error;';
        linesDS(15).line = *blanks;
        linesDS(16 + numfields).line = 'end-proc;';

        numlines = 16 + numfields;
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
// BIRDIE_addLinestoSource : Add lines to indicated source
//
dcl-proc BIRDIE_addLinestoSource export;
    dcl-pi *n;
        library char(10) const;
        srcpf char(10) const;
        member char(10) const;
        type char(10) const;
        text char(50) const;
        linesDS likeds(lines_t) dim(1000) options(*varsize);
        numlines zoned(5);
    end-pi;

    dcl-s file char(21);
    dcl-s num int(10);
    dcl-s cmd varchar(100);
    dcl-s stm varchar(100);
    dcl-s line varchar(200);

    // Trying to create the source member
    file = %trim(library) + '/' + %trim(srcpf);
    cmd = 'ADDPFM FILE(' + %trim(file) + ') MBR(' + %trim(member) + ') TEXT(''' +
    %trim(text) + ''') +
    SRCTYPE(' + %trim(type) + ')';

    exec sql
       call qsys2.qcmdexc(:cmd);

    cmd = 'OVRDBF FILE(SOURCE) TOFILE(' + %trim(file) +') MBR(' + %trim(member) + ')';
    exec sql
       call qsys2.qcmdexc(:cmd);

    stm = 'INSERT INTO SOURCE VALUES ( ?, 0, ? )';

    exec sql
        prepare s1 from :stm;

    for num = 1 to numlines;
        line = linesDS(num).line;
        exec sql
            execute s1 using :num , :line;

    endfor;

end-proc;

