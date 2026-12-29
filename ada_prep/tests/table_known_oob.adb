-- A row that is one of two known values, one of them outside the table: -n has to fail it.
-- expected: FAILED
-- unwind: 1

package body Table_known_oob is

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
      Pick : Short_Integer;
   begin
      Pick := nondet_short;
      if Pick > 0 then
         Row := 3;
      else
         Row := 7;
      end if;
      H := Height (Row);
      pragma Assert (H >= 0.0);
   end Run;

end Table_known_oob;
