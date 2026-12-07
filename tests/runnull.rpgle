**free
// Columns that allow NULL
ctl-opt main(RUNNULL);

/copy qcpylesrc,tstnull_h
/include "tests/check.rpgle"

dcl-proc RUNNULL;
   dcl-ds rec likeds(TSTNULL_t) inz;
   dcl-ds nulls likeds(TSTNULL_nulls_t) inz;
   dcl-s result int(10);
   dcl-s newid int(10);

   // All the columns that allow it are NULL
   rec.nombre = 'Ana';
   rec.activo = 'S';
   nulls.email = *on;
   nulls.limite = *on;
   nulls.baja = *on;
   nulls.read = *on;

   result = TSTNULL_Add(rec : nulls : newid);
   TEST_check('Add returns ' + %char(result) : result = TSTNULL_OK);

   // Previous values must disappear
   rec.email = 'old value';
   rec.limite = 55;
   clear nulls;
   result = TSTNULL_Retrieve(newid : rec : nulls);
   TEST_check('Retrieve returns ' + %char(result) : result = TSTNULL_OK);
   TEST_check('Retrieve gets NULL' : nulls.email and nulls.limite
              and nulls.baja and nulls.read);
   TEST_check('Retrieve clears NULL columns' : rec.limite = 0 and rec.email = '');
   TEST_check('Retrieve gets the rest' : rec.nombre = 'Ana' and rec.activo = 'S');

   // Some of them have a value now
   rec.email = 'ana@example.com';
   nulls.email = *off;
   rec.limite = 1500.75;
   nulls.limite = *off;
   result = TSTNULL_Update(newid : rec : nulls);
   TEST_check('Update returns ' + %char(result) : result = TSTNULL_OK);

   clear rec;
   result = TSTNULL_Retrieve(newid : rec : nulls);
   TEST_check('Retrieve after update returns ' + %char(result) : result = TSTNULL_OK);
   TEST_check('Values replace NULL' : not nulls.email and not nulls.limite
              and nulls.baja and nulls.read);
   TEST_check('Values are kept' : rec.limite = 1500.75
              and rec.email = 'ana@example.com');

   // Back to NULL
   nulls.limite = *on;
   result = TSTNULL_Update(newid : rec : nulls);
   result = TSTNULL_Retrieve(newid : rec : nulls);
   TEST_check('Value back to NULL' : result = TSTNULL_OK and nulls.limite
              and not nulls.email);

   result = TSTNULL_Remove(newid);
   TEST_check('Remove returns ' + %char(result) : result = TSTNULL_OK);

   result = TSTNULL_Retrieve(newid : rec : nulls);
   TEST_check('Retrieve removed returns ' + %char(result) : result = TSTNULL_NOTFOUND);

   if TEST_failures <> '';
      snd-msg *escape 'FAILED: ' + TEST_failures %target(*self:2);
   endif;
end-proc;
