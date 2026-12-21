-- The Guid-test major cycle in one file: direction cosines, velocity in the
-- guidance frame, effective gravity, the pitch steering angle and the turn
-- back to the inertial frame, then a few steps of quaternion propagation.
-- Cut down from Stage2_Major, Computation1, CompAngleR, GuidECITransform and
-- PropagateQ. Position and velocity are any value in a realistic range.
-- Steps sets the size of the problem (the original has 25).
-- expected: SUCCESSFUL

with Ada.Numerics.Generic_Elementary_Functions;

package body Big2_Major is

   type Float32 is digits 6;

   pragma Warnings (Off, "*8-bit Ada Boolean*");
   function assume (B : Boolean) return Boolean;
   pragma Import (C, assume, "assume");
   function nondet_float return Float32;
   pragma Import (C, nondet_float, "__VERIFIER_nondet_float");
   function nondet_short return Short_Integer;
   pragma Import (C, nondet_short, "__VERIFIER_nondet_short");
   Ignore : Boolean;

   Steps : constant := 5;

   type Vec3 is array (Short_Integer range 1 .. 3) of Float32;
   type Quaternion is array (Short_Integer range 1 .. 4) of Float32;
   type Q_Table is array (Short_Integer range 1 .. Steps,
                          Short_Integer range 1 .. 4) of Float32;

   DirCos_Stage2 : constant Vec3 := (-0.2593, -0.1906, 0.9518);

   Position, Velocity, GuidVel : Vec3;
   DirCos, DirCos_U, DirCos_V  : Vec3;
   BRate, TempRes              : Vec3;
   MajorPrev_Q, Temp1, DotQ    : Quaternion;
   Q_Minor                     : Q_Table;
   RadialDist, VelSqr          : Float32;
   EffectiveGravity, AngleR    : Float32;

   function Sine (Value : Float32) return Float32 is
      package Fun is new Ada.Numerics.Generic_Elementary_Functions (Float32);
   begin
      return Fun.Sin (Value);
   end Sine;

   function Cosine (Value : Float32) return Float32 is
      package Fun is new Ada.Numerics.Generic_Elementary_Functions (Float32);
   begin
      return Fun.Cos (Value);
   end Cosine;

   function SquareRoot (Value : Float32) return Float32 is
      package Fun is new Ada.Numerics.Generic_Elementary_Functions (Float32);
   begin
      return Fun.Sqrt (Value);
   end SquareRoot;

   function TanInverse (Value : Float32) return Float32 is
      package Fun is new Ada.Numerics.Generic_Elementary_Functions (Float32);
   begin
      return Fun.Arctan (Value);
   end TanInverse;

   procedure DotProduct (Vec1, Vec2 : in Vec3; DotOut : out Float32) is
   begin
      DotOut := Vec1 (1) * Vec2 (1) + Vec1 (2) * Vec2 (2) + Vec1 (3) * Vec2 (3);
   end DotProduct;

   procedure CrossProduct (Vec1, Vec2 : in Vec3; Vec_Out : out Vec3) is
   begin
      Vec_Out (1) := Vec1 (2) * Vec2 (3) - Vec1 (3) * Vec2 (2);
      Vec_Out (2) := Vec1 (3) * Vec2 (1) - Vec1 (1) * Vec2 (3);
      Vec_Out (3) := Vec1 (1) * Vec2 (2) - Vec1 (2) * Vec2 (1);
   end CrossProduct;

   procedure DirCosine (VecIn : in Vec3; DCOut : out Vec3) is
      TempS : Float32;
   begin
      TempS := SquareRoot (VecIn (1) * VecIn (1) + VecIn (2) * VecIn (2)
                           + VecIn (3) * VecIn (3));
      DCOut (1) := VecIn (1) / TempS;
      DCOut (2) := VecIn (2) / TempS;
      DCOut (3) := VecIn (3) / TempS;
   end DirCosine;

   procedure Multiply (Q1, Q2 : in Quaternion; Q3 : out Quaternion) is
   begin
      Q3 (1) := -Q2 (2) * Q1 (2) - Q2 (3) * Q1 (3) - Q2 (4) * Q1 (4) + Q2 (1) * Q1 (1);
      Q3 (2) :=  Q2 (1) * Q1 (2) + Q2 (4) * Q1 (3) - Q2 (3) * Q1 (4) + Q2 (2) * Q1 (1);
      Q3 (3) := -Q2 (4) * Q1 (2) + Q2 (1) * Q1 (3) + Q2 (2) * Q1 (4) + Q2 (3) * Q1 (1);
      Q3 (4) :=  Q2 (3) * Q1 (2) - Q2 (2) * Q1 (3) + Q2 (1) * Q1 (4) + Q2 (4) * Q1 (1);
   end Multiply;

   procedure Computation1 (Pos, TargetDirCos : in Vec3) is
      Temp    : Vec3;
      RadDist : Float32;
   begin
      RadDist := 1.0 / RadialDist;
      DirCos (1) := Pos (1) * RadDist;
      DirCos (2) := Pos (2) * RadDist;
      DirCos (3) := Pos (3) * RadDist;

      CrossProduct (TargetDirCos, DirCos, Temp);
      DirCosine (Temp, DirCos_U);
      CrossProduct (DirCos, DirCos_U, Temp);
      DirCosine (Temp, DirCos_V);
   end Computation1;

   procedure CompAngleR (Gravity, T : in Float32; Angle : out Float32) is
      DefVel : Float32;
   begin
      DefVel := GuidVel (3) + 561.28 + Gravity * (297.012 - T);
      Angle  := TanInverse (DefVel / 2921.79);
   end CompAngleR;

   procedure GuidECITransform (Angle : in Float32; TransformOut : out Vec3) is
      CosAng, SinAng : Float32;
   begin
      CosAng := Cosine (Angle);
      SinAng := Sine (Angle);
      TransformOut (1) := DirCos_U (1) * CosAng + DirCos (1) * SinAng;
      TransformOut (2) := DirCos_U (2) * CosAng + DirCos (2) * SinAng;
      TransformOut (3) := DirCos_U (3) * CosAng + DirCos (3) * SinAng;
   end GuidECITransform;

   procedure PropagateQ (PrevQ : in out Quaternion; Rate : in Vec3) is
   begin
      Temp1 (1) := 0.0;
      Temp1 (2) := Rate (1) * 0.01;
      Temp1 (3) := Rate (2) * 0.01;
      Temp1 (4) := Rate (3) * 0.01;

      for K in Short_Integer range 1 .. Steps loop
         Multiply (PrevQ, Temp1, DotQ);
         for I in Short_Integer range 1 .. 4 loop
            PrevQ (I) := PrevQ (I) + DotQ (I);
            Q_Minor (K, I) := PrevQ (I);
         end loop;
      end loop;
   end PropagateQ;

   procedure Run is
      Stage_Time : Float32;
      Flag       : Short_Integer := 0;
   begin
      for I in Short_Integer range 1 .. 3 loop
         Position (I) := nondet_float;
         Velocity (I) := nondet_float;
         Ignore := assume (Position (I) >= 1.0e6 and Position (I) <= 4.0e6);
         Ignore := assume (Velocity (I) >= -8.0e3 and Velocity (I) <= 8.0e3);
      end loop;
      RadialDist := nondet_float;
      Stage_Time := nondet_float;
      Ignore := assume (RadialDist >= 6.4e6 and RadialDist <= 6.9e6);
      Ignore := assume (Stage_Time >= 0.0 and Stage_Time <= 297.0);
      MajorPrev_Q := (0.3601, -0.1903, 0.6051, 0.7012);

      Computation1 (Position, DirCos_Stage2);

      DotProduct (DirCos_U, Velocity, GuidVel (1));
      DotProduct (DirCos_V, Velocity, GuidVel (2));
      DotProduct (DirCos, Velocity, GuidVel (3));
      VelSqr := GuidVel (1) * GuidVel (1) + GuidVel (2) * GuidVel (2);

      EffectiveGravity := ((4.0e14 / RadialDist) - VelSqr) / RadialDist;
      if EffectiveGravity > 10.0 then
         EffectiveGravity := 10.0;
      elsif not (EffectiveGravity >= -10.0) then
         EffectiveGravity := -10.0;
      end if;
      if 297.012 - Stage_Time < 5.0 then
         Flag := 1;
      end if;

      CompAngleR (EffectiveGravity, Stage_Time, AngleR);
      GuidECITransform (AngleR, TempRes);
      for I in Short_Integer range 1 .. 3 loop
         BRate (I) := 0.1 * TempRes (I);
      end loop;
      PropagateQ (MajorPrev_Q, BRate);

      pragma Assert (EffectiveGravity >= -10.0 and EffectiveGravity <= 10.0);
      pragma Assert (Flag = 0 or Stage_Time > 292.0);
      pragma Assert (Temp1 (1) = 0.0);
      pragma Assert (DirCos (1) > 0.0 and DirCos (1) < 1.0);
   end Run;

end Big2_Major;
