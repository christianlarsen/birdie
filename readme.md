## Birdie 0.2
## 

This is an utility that creates automatically sources for creating a service program that manages a physical file or table that already exists in the IBMi.

The program algo creates the module and service program object if required.

For using it:


    CALL BIRDIE PARM(
        library,          (req) * Library name where the table is.
        table,            (req) * Table name.
        create srv pgm,   (req) * "Y" if you want the service program to be created.
        prototype src pf, (opt) * Name of prototype source file you want to use. By default "QCPYLESRC"
        rpg src pf,       (opt) * Name of rpg source file you want to use. By default "QRPGLESRC"
        bnd srv src pf,   (opt) * Name of bnd srv source file you want to use. By default "QSRVSRC"
    );

It creates sources for:

    QCPYLESRC - Prototypes  (RPGLE)
    QRPGLESRC - Procedure definitions  (SQLRPGLE)
    QSRVSRC   - Binding service program source definitions  (BND)

It creates (if required), object *SRVPGM with the same name of the table.

NOTES:

    ** You should use it from the same library where the TABLE is.
    ** The name of the table must be less of equal to 8 characters length.
    ** IMPORTANT: 
        It only can create a SRVPGM for tables with CHAR, VARCHAR and ZONED.
        No support on hidden fields.
        If there any "IDENTIDY" fields, there must be together at the first columns.

