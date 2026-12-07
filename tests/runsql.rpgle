**free
// SQL table: identity in the key, several types, a column named like an opcode
ctl-opt main(RUNSQL);

/copy qcpylesrc,tstsql_h
/include "tests/check.rpgle"

dcl-proc RUNSQL;
   dcl-ds rec likeds(TSTSQL_t) inz;
   dcl-ds back likeds(TSTSQL_t) inz;
   dcl-s result int(10);
   dcl-s newid int(10);

   rec.empresa = 1;
   rec.importe = 1234.56;
   rec.alta = d'2099-12-31';
   rec.cambio = %timestamp();
   rec.read = 'S';

   result = TSTSQL_Add(rec : newid);
   TEST_check('Add returns ' + %char(result) : result = TSTSQL_OK);
   TEST_check('Add returns identity ' + %char(newid) : newid > 0);

   rec.importe = -99.01;
   rec.read = 'N';
   result = TSTSQL_Update(1 : newid : rec);
   TEST_check('Update returns ' + %char(result) : result = TSTSQL_OK);

   result = TSTSQL_Retrieve(1 : newid : back);
   TEST_check('Retrieve returns ' + %char(result) : result = TSTSQL_OK);
   TEST_check('Retrieve gets the updated data' : back.importe = rec.importe
              and back.read = rec.read and back.alta = rec.alta);

   result = TSTSQL_Remove(1 : newid);
   TEST_check('Remove returns ' + %char(result) : result = TSTSQL_OK);

   result = TSTSQL_Remove(1 : newid);
   TEST_check('Remove again returns ' + %char(result) : result = TSTSQL_NOTFOUND);

   result = TSTSQL_Update(1 : newid : rec);
   TEST_check('Update removed returns ' + %char(result) : result = TSTSQL_NOTFOUND);

   result = TSTSQL_Retrieve(1 : newid : back);
   TEST_check('Retrieve removed returns ' + %char(result) : result = TSTSQL_NOTFOUND);

   if TEST_failures <> '';
      snd-msg *escape 'FAILED: ' + TEST_failures %target(*self:2);
   endif;
end-proc;
