-- The largest float is still a value of the subtype, so X can be
-- Float32'Last and the assertion fails there.
-- expected: FAILED
-- unwind: 1

package body Range_param_neg is

   procedure Run (X : Float32) is
   begin
      pragma Assert (X < Float32'Last);
   end Run;

end Range_param_neg;
