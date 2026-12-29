-- A search loop that takes up to 3 steps; leaving it needs one more test of
-- the loop condition, so 5 copies.
-- expected: SUCCESSFUL
-- unwind: 5

package body Unroll_ok is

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
      pragma Assert (Row in 2 .. 4 and H >= 113.56 and H <= 146.82);
   end Run;

end Unroll_ok;
