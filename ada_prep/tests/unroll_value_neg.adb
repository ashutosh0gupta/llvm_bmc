-- Unrolled far enough, but the claim is wrong for Goal = 4.
-- expected: FAILED
-- unwind: 5

package body Unroll_value_neg is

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
      Goal  : Short_Integer;
      Found : Boolean := False;
   begin
      Goal := nondet_short;
      Ignore := assume (Goal in 2 .. 4);
      Row := 1;
      while not Found loop
         if Row = Goal then
            Found := True;
         else
            Row := Row + 1;
         end if;
      end loop;
      H := Height (Row);
      pragma Assert (H <= 132.92);
   end Run;

end Unroll_value_neg;
