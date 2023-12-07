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

    //clear linesDS;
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

