-- Middle value of three floats: it is one of them, with one on each side.
-- expected: SUCCESSFUL

procedure Fp2 is

   type Float32 is digits 6;

   pragma Warnings (Off, "*8-bit Ada Boolean*");
   function assume (B : Boolean) return Boolean;
   pragma Import (C, assume, "assume");
   function nondet return Float32;
   pragma Import (C, nondet, "__VERIFIER_nondet_float");
   Ignore : Boolean;

   function Median (X, Y, Z : Float32) return Float32 is
      Lo, Hi : Float32;
   begin
      if X <= Y then
         Lo := X;  Hi := Y;
      else
         Lo := Y;  Hi := X;
      end if;
      if Z < Lo then
         return Lo;
      elsif Z > Hi then
         return Hi;
      else
         return Z;
      end if;
   end Median;

   A, B, C, M : Float32;

begin
   A := nondet;
   B := nondet;
   C := nondet;
   Ignore := assume (abs A <= 1000.0 and abs B <= 1000.0 and abs C <= 1000.0);
   M := Median (A, B, C);
   pragma Assert (M = A or M = B or M = C);
   pragma Assert (M >= A or M >= B);
   pragma Assert ((M <= A or M <= B) and (M <= B or M <= C) and (M <= A or M <= C));
end Fp2;
