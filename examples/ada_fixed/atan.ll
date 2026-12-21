; ModuleID = 'examples/ada_fixed/atan.ll'
source_filename = "examples/ada_fixed/atan.ll"
target datalayout = "e-m:e-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-pc-linux-gnu"

%exception = type <{ i8, i8, i16, i32, i64, ptr, i64, ptr }>
%atan__f32_math__arctan__T75b_BD = type { %string_BOUNDS, [44 x i8] }
%string_BOUNDS = type { i32, i32 }
%atan__AREC1T = type <{ i64, i64 }>
%string_FP = type { ptr, ptr }

@"examples/ada_fixed/atan.for.ref" = private unnamed_addr constant float 0x3FF921FB60000000
@"examples/ada_fixed/atan.for.ref.1" = private unnamed_addr constant float 0x3F36A09E60000000
@ada__numerics__argument_error = external dso_local global %exception, align 8
@"examples/ada_fixed/atan.for.ref.2" = private unnamed_addr constant %atan__f32_math__arctan__T75b_BD { %string_BOUNDS { i32 1, i32 44 }, [44 x i8] c"a-ngelfu.adb:394 instantiated at atan.adb:17" }

; Function Attrs: uwtable
define dso_local void @_ada_atan() #0 {
entry:
  %AREC1 = alloca %atan__AREC1T, align 8
  %ignore = alloca i8, align 1
  %a = alloca float, align 4
  %b = alloca float, align 4
  %inc = alloca float, align 4
  %i = alloca i16, align 2
  br label %1

0:                                                ; preds = %1
  store float 0x3F999999A0000000, ptr %a, align 4, !tbaa !3
  store float 2.500000e-01, ptr %inc, align 4, !tbaa !8
  store i16 0, ptr %i, align 2, !tbaa !10
  br label %5

1:                                                ; preds = %entry
  %2 = getelementptr inbounds %atan__AREC1T, ptr %AREC1, i32 0, i32 0
  store i64 ptrtoint (ptr @"examples/ada_fixed/atan.for.ref" to i64), ptr %2, align 8, !tbaa !13
  %3 = getelementptr inbounds %atan__AREC1T, ptr %AREC1, i32 0, i32 1
  store i64 ptrtoint (ptr @"examples/ada_fixed/atan.for.ref.1" to i64), ptr %3, align 8, !tbaa !16
  br label %0

4:                                                ; preds = %5
  ret void

5:                                                ; preds = %5, %0
  %6 = load float, ptr %a, align 4, !tbaa !3
  %7 = call float @atan__f32_math__arctan(float %6, float 1.000000e+00, ptr nest align 8 %AREC1)
  store float %7, ptr %b, align 4, !tbaa !18
  %8 = load float, ptr %b, align 4, !tbaa !18
  %9 = fcmp ogt float %8, 0.000000e+00
  %10 = zext i1 %9 to i8
  %11 = call i8 @assert(i8 %10)
  store i8 %11, ptr %ignore, align 1, !tbaa !20
  %12 = load float, ptr %b, align 4, !tbaa !18
  %13 = fcmp olt float %12, 0x3FF921FF20000000
  %14 = zext i1 %13 to i8
  %15 = call i8 @assert(i8 %14)
  store i8 %15, ptr %ignore, align 1, !tbaa !20
  %16 = load float, ptr %a, align 4, !tbaa !3
  %17 = load float, ptr %inc, align 4, !tbaa !8
  %18 = fadd float %16, %17
  store float %18, ptr %a, align 4, !tbaa !3
  %19 = load i16, ptr %i, align 2, !tbaa !10
  %20 = add nsw i16 %19, 1
  store i16 %20, ptr %i, align 2, !tbaa !10
  %21 = icmp ne i16 %19, 37
  br i1 %21, label %5, label %4
}

; Function Attrs: uwtable
define internal float @atan__f32_math__arctan(float %y, float %x, ptr nest noalias readonly captures(none) dereferenceable(16) %AREC3F) #0 {
entry:
  %0 = fcmp oeq float %x, 0.000000e+00
  br i1 %0, label %short.circuit, label %2

1:                                                ; preds = %short.circuit
  call void @__gnat_raise_exception(ptr align 8 @ada__numerics__argument_error, %string_FP { ptr getelementptr inbounds (%atan__f32_math__arctan__T75b_BD, ptr @"examples/ada_fixed/atan.for.ref.2", i32 0, i32 1), ptr inttoptr (i64 add (i64 ptrtoint (ptr getelementptr inbounds (%atan__f32_math__arctan__T75b_BD, ptr @"examples/ada_fixed/atan.for.ref.2", i32 0, i32 1) to i64), i64 -8) to ptr) })
  br label %12

2:                                                ; preds = %short.circuit, %entry
  %3 = fcmp oeq float %y, 0.000000e+00
  br i1 %3, label %4, label %6

4:                                                ; preds = %2
  %5 = fcmp ogt float %x, 0.000000e+00
  br i1 %5, label %14, label %15

6:                                                ; preds = %2
  %7 = fcmp oeq float %x, 0.000000e+00
  br i1 %7, label %8, label %10

8:                                                ; preds = %6
  %9 = call float @system__fat_flt__attr_float__copy_sign(float 0x3FF921FB60000000, float %y)
  ret float %9

10:                                               ; preds = %6
  %11 = call float @atan__f32_math__local_atan(float %y, float %x, ptr nest align 8 %AREC3F)
  ret float %11

12:                                               ; preds = %18, %1
  ret float undef

short.circuit:                                    ; preds = %entry
  %13 = fcmp oeq float %y, 0.000000e+00
  br i1 %13, label %1, label %2

14:                                               ; preds = %4
  ret float 0.000000e+00

15:                                               ; preds = %4
  %16 = call float @system__fat_flt__attr_float__copy_sign(float 1.000000e+00, float %y)
  %17 = fmul float 0x400921FB60000000, %16
  ret float %17

18:                                               ; No predecessors!
  br label %12
}

; Function Attrs: uwtable
define internal float @atan__f32_math__local_atan(float %y, float %x, ptr nest noalias readonly captures(none) dereferenceable(16) %AREC4F) #0 {
entry:
  %z = alloca float, align 4
  %raw_atan = alloca float, align 4
  %0 = fcmp oge float %y, 0.000000e+00
  %1 = fneg float %y
  %ABS = select i1 %0, float %y, float %1
  %2 = fcmp oge float %x, 0.000000e+00
  %3 = fneg float %x
  %ABS1 = select i1 %2, float %x, float %3
  %4 = fcmp ogt float %ABS, %ABS1
  br i1 %4, label %12, label %8

i.e.phi:                                          ; preds = %8, %12
  %5 = phi float [ %ABS2, %12 ], [ %ABS3, %8 ]
  store float %5, ptr %z, align 4, !tbaa !23
  %6 = load float, ptr %z, align 4, !tbaa !23
  %7 = fcmp olt float %6, 0x3F36A09E60000000
  br i1 %7, label %28, label %22

8:                                                ; preds = %entry
  %9 = fdiv float %y, %x
  %10 = fcmp oge float %9, 0.000000e+00
  %11 = fneg float %9
  %ABS3 = select i1 %10, float %9, float %11
  br label %i.e.phi

12:                                               ; preds = %entry
  %13 = fdiv float %x, %y
  %14 = fcmp oge float %13, 0.000000e+00
  %15 = fneg float %13
  %ABS2 = select i1 %14, float %13, float %15
  br label %i.e.phi

i.e.phi4:                                         ; preds = %25, %30, %28
  %16 = phi float [ %29, %28 ], [ 0x3FE921FB60000000, %30 ], [ %27, %25 ]
  store float %16, ptr %raw_atan, align 4, !tbaa !25
  %17 = fcmp oge float %y, 0.000000e+00
  %18 = fneg float %y
  %ABS5 = select i1 %17, float %y, float %18
  %19 = fcmp oge float %x, 0.000000e+00
  %20 = fneg float %x
  %ABS6 = select i1 %19, float %x, float %20
  %21 = fcmp ogt float %ABS5, %ABS6
  br i1 %21, label %31, label %34

22:                                               ; preds = %i.e.phi
  %23 = load float, ptr %z, align 4, !tbaa !23
  %24 = fcmp oeq float %23, 1.000000e+00
  br i1 %24, label %30, label %25

25:                                               ; preds = %22
  %26 = load float, ptr %z, align 4, !tbaa !23
  %27 = call float @ada__numerics__aux_short_float__atan(float %26)
  br label %i.e.phi4

28:                                               ; preds = %i.e.phi
  %29 = load float, ptr %z, align 4, !tbaa !23
  br label %i.e.phi4

30:                                               ; preds = %22
  br label %i.e.phi4

31:                                               ; preds = %i.e.phi4
  %32 = load float, ptr %raw_atan, align 4, !tbaa !25
  %33 = fsub float 0x3FF921FB60000000, %32
  store float %33, ptr %raw_atan, align 4, !tbaa !25
  br label %34

34:                                               ; preds = %31, %i.e.phi4
  %35 = fcmp ogt float %x, 0.000000e+00
  br i1 %35, label %36, label %39

36:                                               ; preds = %34
  %37 = load float, ptr %raw_atan, align 4
  %38 = call float @system__fat_flt__attr_float__copy_sign(float %37, float %y)
  ret float %38

39:                                               ; preds = %34
  %40 = load float, ptr %raw_atan, align 4, !tbaa !25
  %41 = fsub float 0x400921FB60000000, %40
  %42 = call float @system__fat_flt__attr_float__copy_sign(float %41, float %y)
  ret float %42

43:                                               ; No predecessors!
  ret float undef
}

; Function Attrs: uwtable
declare i8 @assert(i8) #0

; Function Attrs: alwaysinline memory(read) uwtable
declare float @ada__numerics__aux_short_float__atan(float) #1

; Function Attrs: noreturn uwtable
declare void @__gnat_raise_exception(ptr, %string_FP) #2

; Function Attrs: memory(read) uwtable
declare float @system__fat_flt__attr_float__copy_sign(float, float) #3

attributes #0 = { uwtable "target-cpu"="x86-64" }
attributes #1 = { alwaysinline memory(read) uwtable "target-cpu"="x86-64" }
attributes #2 = { noreturn uwtable "target-cpu"="x86-64" }
attributes #3 = { memory(read) uwtable "target-cpu"="x86-64" }

!llvm.module.flags = !{!0, !1, !2}

!0 = !{i32 8, !"PIC Level", i32 2}
!1 = !{i32 7, !"PIE Level", i32 2}
!2 = !{i32 7, !"uwtable", i32 2}
!3 = !{!4, !4, i64 0, i64 4}
!4 = !{!5, i64 4, !"atan__float32#T4"}
!5 = !{!6, i64 4, !"atan__float32#TN"}
!6 = !{!7, i64 4, !"atan__Tfloat32B#TN"}
!7 = !{!"Ada Root"}
!8 = !{!9, !9, i64 0, i64 4}
!9 = !{!5, i64 4, !"atan__float32#T6"}
!10 = !{!11, !11, i64 0, i64 2}
!11 = !{!12, i64 2, !"short_integerB#T7"}
!12 = !{!7, i64 2, !"short_integerB#TN"}
!13 = !{!14, !14, i64 0, i64 8}
!14 = !{!15, i64 8, !"system__address#T0"}
!15 = !{!7, i64 8, !"system__address#TN"}
!16 = !{!17, !17, i64 0, i64 8}
!17 = !{!15, i64 8, !"system__address#T1"}
!18 = !{!19, !19, i64 0, i64 4}
!19 = !{!5, i64 4, !"atan__float32#T5"}
!20 = !{!21, !21, i64 0, i64 1}
!21 = !{!22, i64 1, !"boolean#T3"}
!22 = !{!7, i64 1, !"boolean#TN"}
!23 = !{!24, !24, i64 0, i64 4}
!24 = !{!6, i64 4, !"atan__Tfloat32B#T20"}
!25 = !{!26, !26, i64 0, i64 4}
!26 = !{!6, i64 4, !"atan__Tfloat32B#T21"}
