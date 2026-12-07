**free
// DDS file with a unique key, a binary field and an alias
ctl-opt main(RUNDDS);

/copy qcpylesrc,tstdds_h
/include "tests/check.rpgle"

dcl-proc RUNDDS;
   dcl-ds rec likeds(TSTDDS_t) inz;
   dcl-s result int(10);

   rec.empresa = 1;
   rec.codigo = 10;
   rec.customer_name = 'Test';
   rec.importe = 1234.56;
   rec.contador = 123456789;
   rec.alta = d'2099-12-31';

   result = TSTDDS_Add(rec);
   TEST_check('Add returns ' + %char(result) : result = TSTDDS_OK);

   result = TSTDDS_Add(rec);
   TEST_check('Add duplicate returns ' + %char(result) : result = -803);

   rec.customer_name = 'Changed';
   result = TSTDDS_Update(1 : 10 : rec);
   TEST_check('Update returns ' + %char(result) : result = TSTDDS_OK);

   clear rec;
   result = TSTDDS_Retrieve(1 : 10 : rec);
   TEST_check('Retrieve returns ' + %char(result) : result = TSTDDS_OK);
   TEST_check('Retrieve gets the updated data' : rec.customer_name = 'Changed'
              and rec.contador = 123456789 and rec.importe = 1234.56);

   result = TSTDDS_Remove(1 : 10);
   TEST_check('Remove returns ' + %char(result) : result = TSTDDS_OK);

   result = TSTDDS_Retrieve(1 : 10 : rec);
   TEST_check('Retrieve removed returns ' + %char(result) : result = TSTDDS_NOTFOUND);

   if TEST_failures <> '';
      snd-msg *escape 'FAILED: ' + TEST_failures %target(*self:2);
   endif;
end-proc;
