-- As range_rows_ok, but claims a step above 13.91: rows 3 and 4 are 13.90 apart.
-- expected: FAILED
-- unwind: 1

package body Range_rows_neg is

   type Float32 is digits 6;

   pragma Warnings (Off, "*8-bit Ada Boolean*");
   function assume (B : Boolean) return Boolean;
   pragma Import (C, assume, "assume");
   function nondet_short return Short_Integer;
   pragma Import (C, nondet_short, "__VERIFIER_nondet_short");
   Ignore : Boolean;

   type Table is array (Short_Integer range 1 .. 6) of Float32;
   Distance : constant Table := (21.43, 113.56, 132.92, 146.82, 164.73, 201.98);

   Row  : Short_Integer;
   Step : Float32;

   procedure Run is
   begin
      Row := nondet_short;
      Ignore := assume (Row in 2 .. 5);
      Step := Distance (Row) - Distance (Row - 1);
      pragma Assert (Step > 13.91);
   end Run;

end Range_rows_neg;
