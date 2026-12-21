; ModuleID = 'examples/ada_fixed/easter.ll'
source_filename = "examples/ada_fixed/easter.ll"
target datalayout = "e-m:e-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-pc-linux-gnu"

; Function Attrs: uwtable
define dso_local void @_ada_easter() #0 {
entry:
  %ignore = alloca i8, align 1
  %mm = alloca i16, align 2
  %dd = alloca i16, align 2
  %yy = alloca i16, align 2
  %month = alloca i16, align 2
  %year = alloca i16, align 2
  %cent = alloca i16, align 2
  %offset = alloca i16, align 2
  %n = alloca i16, align 2
  %0 = load i16, ptr %dd, align 2, !tbaa !3
  %1 = icmp sge i16 %0, 1
  %2 = icmp sle i16 %0, 31
  %3 = and i1 %1, %2
  %4 = zext i1 %3 to i8
  %5 = call i8 @assume(i8 %4)
  store i8 %5, ptr %ignore, align 1, !tbaa !8
  %6 = load i16, ptr %mm, align 2, !tbaa !11
  %7 = icmp sge i16 %6, 1
  %8 = icmp sle i16 %6, 12
  %9 = and i1 %7, %8
  %10 = zext i1 %9 to i8
  %11 = call i8 @assume(i8 %10)
  store i8 %11, ptr %ignore, align 1, !tbaa !8
  %12 = load i16, ptr %yy, align 2, !tbaa !13
  %13 = icmp sge i16 %12, 1900
  %14 = icmp sle i16 %12, 2100
  %15 = and i1 %13, %14
  %16 = zext i1 %15 to i8
  %17 = call i8 @assume(i8 %16)
  store i8 %17, ptr %ignore, align 1, !tbaa !8
  %18 = load i16, ptr %mm, align 2, !tbaa !11
  switch i16 %18, label %54 [
    i16 1, label %49
    i16 2, label %49
  ]

19:                                               ; preds = %54, %49
  %20 = load i16, ptr %year, align 2, !tbaa !15
  %21 = sdiv i16 %20, 100
  store i16 %21, ptr %cent, align 2, !tbaa !17
  %22 = load i16, ptr %year, align 2, !tbaa !15
  %23 = srem i16 %22, 100
  store i16 %23, ptr %offset, align 2, !tbaa !19
  %24 = load i16, ptr %month, align 2, !tbaa !21
  %25 = mul nsw i16 13, %24
  %26 = sub nsw i16 %25, 1
  %27 = sdiv i16 %26, 5
  %28 = load i16, ptr %dd, align 2, !tbaa !3
  %29 = add nsw i16 %27, %28
  %30 = load i16, ptr %offset, align 2, !tbaa !19
  %31 = add nsw i16 %29, %30
  %32 = load i16, ptr %offset, align 2, !tbaa !19
  %33 = sdiv i16 %32, 4
  %34 = add nsw i16 %31, %33
  %35 = load i16, ptr %cent, align 2, !tbaa !17
  %36 = sdiv i16 %35, 4
  %37 = add nsw i16 %34, %36
  store i16 %37, ptr %n, align 2, !tbaa !23
  %38 = load i16, ptr %n, align 2, !tbaa !23
  %39 = load i16, ptr %cent, align 2, !tbaa !17
  %40 = mul nsw i16 2, %39
  %41 = sub nsw i16 %38, %40
  %42 = add nsw i16 %41, 77
  store i16 %42, ptr %n, align 2, !tbaa !23
  %43 = load i16, ptr %n, align 2, !tbaa !23
  %44 = load i16, ptr %n, align 2, !tbaa !23
  %45 = sdiv i16 %44, 7
  %46 = mul nsw i16 7, %45
  %47 = sub nsw i16 %43, %46
  store i16 %47, ptr %n, align 2, !tbaa !23
  %48 = load i16, ptr %n, align 2, !tbaa !23
  switch i16 %48, label %72 [
    i16 0, label %65
    i16 1, label %66
    i16 2, label %67
    i16 3, label %68
    i16 4, label %69
    i16 5, label %70
    i16 6, label %71
  ]

49:                                               ; preds = %entry, %entry
  %50 = load i16, ptr %mm, align 2, !tbaa !11
  %51 = add nsw i16 %50, 10
  store i16 %51, ptr %month, align 2, !tbaa !21
  %52 = load i16, ptr %yy, align 2, !tbaa !13
  %53 = sub nsw i16 %52, 1
  store i16 %53, ptr %year, align 2, !tbaa !15
  br label %19

54:                                               ; preds = %entry
  %55 = load i16, ptr %mm, align 2, !tbaa !11
  %56 = sub nsw i16 %55, 2
  store i16 %56, ptr %month, align 2, !tbaa !21
  %57 = load i16, ptr %yy, align 2, !tbaa !13
  store i16 %57, ptr %year, align 2, !tbaa !15
  br label %19

58:                                               ; preds = %72, %71, %70, %69, %68, %67, %66, %65
  %59 = load i16, ptr %n, align 2, !tbaa !23
  %60 = icmp sge i16 %59, 0
  %61 = icmp sle i16 %59, 6
  %62 = and i1 %60, %61
  %63 = zext i1 %62 to i8
  %64 = call i8 @assert(i8 %63)
  store i8 %64, ptr %ignore, align 1, !tbaa !8
  ret void

65:                                               ; preds = %19
  br label %58

66:                                               ; preds = %19
  br label %58

67:                                               ; preds = %19
  br label %58

68:                                               ; preds = %19
  br label %58

69:                                               ; preds = %19
  br label %58

70:                                               ; preds = %19
  br label %58

71:                                               ; preds = %19
  br label %58

72:                                               ; preds = %19
  br label %58
}

; Function Attrs: uwtable
declare i8 @assume(i8) #0

; Function Attrs: uwtable
declare i8 @assert(i8) #0

attributes #0 = { uwtable "target-cpu"="x86-64" }

!llvm.module.flags = !{!0, !1, !2}

!0 = !{i32 8, !"PIC Level", i32 2}
!1 = !{i32 7, !"PIE Level", i32 2}
!2 = !{i32 7, !"uwtable", i32 2}
!3 = !{!4, !4, i64 0, i64 2}
!4 = !{!5, i64 2, !"short_integer#T2"}
!5 = !{!6, i64 2, !"short_integer#TN"}
!6 = !{!7, i64 2, !"short_integerB#TN"}
!7 = !{!"Ada Root"}
!8 = !{!9, !9, i64 0, i64 1}
!9 = !{!10, i64 1, !"boolean#T0"}
!10 = !{!7, i64 1, !"boolean#TN"}
!11 = !{!12, !12, i64 0, i64 2}
!12 = !{!5, i64 2, !"short_integer#T1"}
!13 = !{!14, !14, i64 0, i64 2}
!14 = !{!5, i64 2, !"short_integer#T3"}
!15 = !{!16, !16, i64 0, i64 2}
!16 = !{!5, i64 2, !"short_integer#T5"}
!17 = !{!18, !18, i64 0, i64 2}
!18 = !{!5, i64 2, !"short_integer#T6"}
!19 = !{!20, !20, i64 0, i64 2}
!20 = !{!5, i64 2, !"short_integer#T7"}
!21 = !{!22, !22, i64 0, i64 2}
!22 = !{!5, i64 2, !"short_integer#T4"}
!23 = !{!24, !24, i64 0, i64 2}
!24 = !{!5, i64 2, !"short_integer#T8"}
