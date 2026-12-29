-- A row out of the table whose value is never used: the read still has to fail -n.
-- expected: FAILED
-- unwind: 1

package body Table_dead_oob is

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
      pragma Assert (Row < 7);
   end Run;

end Table_dead_oob;
