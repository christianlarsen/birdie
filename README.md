# Birdie

Birdie generates a service program to access a Db2 for i table. Give it a
table that already exists, and it reads the definition from the catalog and
writes the RPG sources for you:

- a copybook, with a template of the record and the prototypes,
- an SQLRPGLE module, with the procedures to add, update, remove and
  retrieve records, and
- the binder source.

If you want, it also compiles them and creates the `*SRVPGM`.

The result is plain free-format RPG with embedded SQL. The generated code
doesn't need Birdie to compile or to run.

## What's in the repo

```
qcmdsrc/birdie.cmd                BIRDIE: the command you run
qrpglesrc/birdie.rpgle            The program behind the command
qrpglesrc/birdie.mod.sqlrpgle     Reads the table, generates and compiles the sources
qcpylesrc/birdie_h.rpgle          Templates, constants and prototypes
examples/customer.sql             Example table and source files (not part of the build)
tests/                            Tests: tables, test programs and tests/run.sh
makefile                          Builds everything with GNU make
```

## Building

Requirements: IBM i with an ILE RPG compiler that supports `%UPPER`, `%LOWER`
and `SND-MSG` (tested on IBM i 7.5), the SQL precompiler, plus
`git` and GNU `make` from the IBM i open source packages
(`yum install git make-gnu`).

From a PASE shell (SSH) or QSH on your IBM i:

```sh
export PATH=/QOpenSys/pkgs/bin:$PATH
git clone https://github.com/christianlarsen/birdie.git
cd birdie
gmake BIN_LIB=MYLIB
```

The first line is needed when `git` and `gmake` are not found: the open source
packages are installed in `/QOpenSys/pkgs/bin`, which is often not in the
`PATH`. Instead, you can run them with their full path:

```sh
/QOpenSys/pkgs/bin/git clone https://github.com/christianlarsen/birdie.git
cd birdie
/QOpenSys/pkgs/bin/gmake BIN_LIB=MYLIB
```

Run `gmake` from the directory of the project.

`BIN_LIB` is the library that will hold the program and the command. It is
required, and it must exist. No library or path is hard-coded, so you can
build the project from any directory into any library.

The build replaces the program and the command `BIRDIE` in that library, and uses two
temporary modules there: `BIRDIEPGM` and `BIRDIEMOD`.

### From VS Code (Code for IBM i)

Open the folder and run the **Build all** action. It deploys the sources to
your IFS deploy directory and runs `gmake` with your current library
(`&CURLIB`) as `BIN_LIB`.

### Tests

```sh
gmake test BIN_LIB=MYLIB TEST_LIB=BIRDTEST
```

It builds Birdie, creates test tables and DDS files, generates their service
programs, and uses them from test programs. It also checks what Birdie must
reject. It ends with a summary, and with an error if any test failed.

**Everything in `TEST_LIB` is deleted.** If the library doesn't exist, it is
created. If it exists, it must be empty or have been created by the tests:
otherwise they don't start. It can't be `BIN_LIB` or a library whose name
starts with Q.

## Using it

```
BIRDIE TABLE(MYLIB/CUSTOMER)
```

The library where you built Birdie must be in your library list. Otherwise,
qualify the command.

| Parameter | Default | Description |
| --- | --- | --- |
| `TABLE` | (required) | Library and name of the table. The name has 8 characters at most. |
| `TOLIB` | `*TABLELIB` | Library for the sources and the service program. By default, the one of the table. |
| `CPYSRCF` | `QCPYLESRC` | Source file for the copybook |
| `RPGSRCF` | `QRPGLESRC` | Source file for the module |
| `BNDSRCF` | `QSRVSRC` | Source file for the binder source |
| `REPLACE` | `*NO` | `*NO`: stop if anything already exists. `*YES`: overwrite what Birdie generated. |
| `CREATE` | `*YES` | `*YES`: create the service program. `*NO`: only generate the sources. |

If something goes wrong, the command ends with an escape message (`CPF9897`),
so you can use `MONMSG` in a CL program.

The source files must already exist in `TOLIB`. For a table
called `CUSTOMER`, Birdie creates:

| Object or member | Where | What it is |
| --- | --- | --- |
| `CUSTOMER_H` | `QCPYLESRC` | Template and prototypes |
| `CUSTOMER` | `QRPGLESRC` | Procedures |
| `CUSTOMER` | `QSRVSRC` | Binder source |
| `CUSTOMER` `*SRVPGM` | `TOLIB` | Service program (unless `CREATE(*NO)`) |

To try it, run [`examples/customer.sql`](examples/customer.sql) and then:

```
BIRDIE TABLE(MYLIB/CUSTOMER)
```

## What it generates

Part of the copybook:

```rpgle
// Result of the procedures: OK, NOTFOUND, or the SQLCODE (negative) if error
dcl-s CUSTOMER_status_t int(10) template;
dcl-c CUSTOMER_OK 0;
dcl-c CUSTOMER_NOTFOUND 100;

dcl-ds CUSTOMER_t qualified template;
   name    varchar(50);
   country char(2);
   balance packed(11:2);
   created date;
end-ds;

// Retrieves a record by its key
dcl-pr CUSTOMER_Retrieve like(CUSTOMER_status_t);
   id int(10) const;
   record likeds(CUSTOMER_t);
end-pr;
```

And the procedure:

```rpgle
// ---------------------------------------------------------------
// CUSTOMER_Retrieve : Retrieves a record by its key
// ---------------------------------------------------------------
dcl-proc CUSTOMER_Retrieve export;
   dcl-pi *n like(CUSTOMER_status_t);
      id int(10) const;
      record likeds(CUSTOMER_t);
   end-pi;

   exec sql
      select name,
             country,
             balance,
             created
        into :record
        from customer
       where id = :id;

   if sqlcode < 0 or sqlcode = CUSTOMER_NOTFOUND;
      return sqlcode;
   endif;

   return CUSTOMER_OK;

end-proc;
```

To use it from your own program, bind it to the service program and:

```rpgle
/copy qcpylesrc,customer_h

dcl-ds customer likeds(CUSTOMER_t);
dcl-s status like(CUSTOMER_status_t);

status = CUSTOMER_Retrieve(1 : customer);

select;
when status = CUSTOMER_NOTFOUND;
   // It doesn't exist
when status < 0;
   // SQL error: status is the SQLCODE
endsl;
```

The parameters of the key are in the order of the key, as it is defined in the
table (`primary key (...)`, or the `K` lines in DDS).

All the procedures return a status: `CUSTOMER_OK`, `CUSTOMER_NOTFOUND`, or the
SQLCODE (always negative) if there was an SQL error. Everything the copybook
defines starts with the name of the table, so you can include the copybooks of
several tables in the same program.

## NULL values

If the table has columns that allow `NULL`, the copybook also defines a
structure with an indicator for each one of them, and `_Add`, `_Update` and
`_Retrieve` have one more parameter after the record. For a table `PERSON` with
a column `EMAIL` that allows `NULL`:

```rpgle
dcl-ds person likeds(PERSON_t);
dcl-ds nulls likeds(PERSON_nulls_t);

status = PERSON_Retrieve(1 : person : nulls);

if status = PERSON_OK and nulls.email;
   // EMAIL is NULL
endif;
```

If the data of one of those columns can't be converted (for example, blanks in
a zoned field), `_Retrieve` returns -802. It's never treated as `NULL`.

## Overwriting

Everything Birdie generates is marked with `Generated by BIRDIE`: in the
first lines of the sources, and in the text of the service program.

With `REPLACE(*YES)`, Birdie only overwrites what has the mark (or empty
members). If you change a generated source and want to keep it, remove the
mark. The checks are done before any member is written.

## When the table changes

The signature of the service program includes a hash of the columns of the
table: names, types, order, identity, key and which ones allow `NULL`. If you change the table
and generate again, the signature changes too, and the programs bound to the
previous one get a signature violation (`MCH4431`) instead of working with a
wrong record. Recompile them with the new copybook.

## Limitations

- The table must have 500 columns at most, and a primary key. A physical file
  created with DDS can have a unique key instead (`UNIQUE`).
- Logical files are not supported, and only the first member of a physical
  file is used.
- Binary fields with decimals (DDS type `B`) are not supported.
- Supported types: `CHAR`, `VARCHAR`, `NUMERIC`, `DECIMAL`, `SMALLINT`,
  `INTEGER`, `BIGINT`, `DATE`, `TIME` and `TIMESTAMP`.
- The columns of the key can't allow `NULL`.
- Column names must be valid RPG names (no quoted names).
- Identity columns are not part of the record: `_Add` returns the generated
  value in a parameter. Hidden columns are ignored unless they are part of
  the primary key.
- `_Update` doesn't change the key: it ignores the key columns of the record. It
  is not generated if there is nothing else to update.
- The generated code uses unqualified table names: the table must be in the
  library list when it runs.
- The generated code runs without commitment control (`commit = *none`).

## License

[MIT](LICENSE)
