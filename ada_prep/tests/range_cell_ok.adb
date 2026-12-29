-- Tab (K) for K in 1 .. 2 still holds 1.0 or 2.0: the store went to K + 2.
-- expected: SUCCESSFUL
-- unwind: 1

package body Range_cell_ok is

   type Float32 is digits 6;
   type Counter is mod 2**16;

   pragma Warnings (Off, "*8-bit Ada Boolean*");
   function assume (B : Boolean) return Boolean;
   pragma Import (C, assume, "assume");
   function nondet_float return Float32;
   pragma Import (C, nondet_float, "__VERIFIER_nondet_float");
   function nondet_counter return Counter;
   pragma Import (C, nondet_counter, "__VERIFIER_nondet_ushort");
   Ignore : Boolean;

   type Table is array (1 .. 4) of Float32;
   Tab  : Table := (1.0, 2.0, 3.0, 4.0);
   X, Y : Float32;
   C    : Counter;
   K    : Integer;

   procedure Run is
   begin
      X := nondet_float;
      Ignore := assume (X >= 0.0 and X <= 1.0);
      C := nondet_counter;
      Ignore := assume (C in 1 .. 2);
      K := Integer (C);
      Tab (K + 2) := X;
      Y := Tab (K);
      pragma Assert (Y <= 2.0);
   end Run;

end Range_cell_ok;
