**free
// SQL table: the key is (pedido, linea), and linea is the first column.
// Parameters must follow the order of the key.
ctl-opt main(RUNORDER);

/copy qcpylesrc,tstorder_h
/include "tests/check.rpgle"

dcl-proc RUNORDER;
   dcl-ds rec likeds(TSTORDER_t) inz;
   dcl-s result int(10);

   // Two records with the values of the key swapped
   rec.pedido = 7;
   rec.linea = 1;
   rec.texto = 'order 7, line 1';
   result = TSTORDER_Add(rec);
   TEST_check('Add returns ' + %char(result) : result = TSTORDER_OK);

   rec.pedido = 1;
   rec.linea = 7;
   rec.texto = 'order 1, line 7';
   result = TSTORDER_Add(rec);
   TEST_check('Add second returns ' + %char(result) : result = TSTORDER_OK);

   // Parameters: pedido, linea
   clear rec;
   result = TSTORDER_Retrieve(7 : 1 : rec);
   TEST_check('Retrieve returns ' + %char(result) : result = TSTORDER_OK);
   TEST_check('Retrieve gets the record of the key in order, got ' + %trim(rec.texto)
              : %trim(rec.texto) = 'order 7, line 1');

   rec.texto = 'changed';
   result = TSTORDER_Update(7 : 1 : rec);
   TEST_check('Update returns ' + %char(result) : result = TSTORDER_OK);

   result = TSTORDER_Retrieve(1 : 7 : rec);
   TEST_check('Update changes only its record' : %trim(rec.texto) = 'order 1, line 7');

   result = TSTORDER_Remove(7 : 1);
   TEST_check('Remove returns ' + %char(result) : result = TSTORDER_OK);

   result = TSTORDER_Retrieve(1 : 7 : rec);
   TEST_check('Remove deletes only its record' : result = TSTORDER_OK);

   if TEST_failures <> '';
      snd-msg *escape 'FAILED: ' + TEST_failures %target(*self:2);
   endif;
end-proc;
