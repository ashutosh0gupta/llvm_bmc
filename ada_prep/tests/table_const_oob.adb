-- A row known before any search, row 0, one before the table: LLVM folds such a read early, so -n must still see it.
-- expected: FAILED
-- unwind: 1

package body Table_const_oob is

   type Float32 is digits 6;

   pragma Warnings (Off, "*8-bit Ada Boolean*");
   function assume (B : Boolean) return Boolean;
   pragma Import (C, assume, "assume");
   function nondet_short return Short_Integer;
   pragma Import (C, nondet_short, "__VERIFIER_nondet_short");
   Ignore : Boolean;

   type Table is array (Short_Integer range 1 .. 6) of Float32;
   Height : constant Table := (21.43, 113.56, 132.92, 146.82, 164.73, 201.98);

   Row : Short_Integer;
   H   : Float32;

   procedure Run is
   begin
      Row := 0;
      H := Height (Row);
      pragma Assert (H >= 0.0);
   end Run;

end Table_const_oob;
