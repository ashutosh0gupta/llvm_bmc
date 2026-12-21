; ModuleID = 'examples/ada_fixed/queens.ll'
source_filename = "examples/ada_fixed/queens.ll"
target datalayout = "e-m:e-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-pc-linux-gnu"

%queens__AREC1T = type <{ i64, i64, i64, i64, i64, i64 }>

; Function Attrs: uwtable
define dso_local void @_ada_queens() #0 {
entry:
  %AREC1 = alloca %queens__AREC1T, align 8
  %ignore = alloca i8, align 1
  %x = alloca [8 x i16], align 8
  %col = alloca [8 x i8], align 8
  %up = alloca [15 x i8], align 8
  %down = alloca [15 x i8], align 8
  %n = alloca i16, align 2
  %k = alloca i16, align 2
  %count = alloca i16, align 2
  %0 = getelementptr inbounds %queens__AREC1T, ptr %AREC1, i32 0, i32 4
  %attr.address = ptrtoint ptr %x to i64
  store i64 %attr.address, ptr %0, align 8, !tbaa !3
  %1 = getelementptr inbounds %queens__AREC1T, ptr %AREC1, i32 0, i32 3
  %attr.address1 = ptrtoint ptr %col to i64
  store i64 %attr.address1, ptr %1, align 8, !tbaa !7
  %2 = getelementptr inbounds %queens__AREC1T, ptr %AREC1, i32 0, i32 2
  %attr.address2 = ptrtoint ptr %up to i64
  store i64 %attr.address2, ptr %2, align 8, !tbaa !9
  %3 = getelementptr inbounds %queens__AREC1T, ptr %AREC1, i32 0, i32 0
  %attr.address3 = ptrtoint ptr %down to i64
  store i64 %attr.address3, ptr %3, align 8, !tbaa !11
  store i16 0, ptr %n, align 2, !tbaa !13
  %4 = getelementptr inbounds %queens__AREC1T, ptr %AREC1, i32 0, i32 1
  %attr.address4 = ptrtoint ptr %n to i64
  store i64 %attr.address4, ptr %4, align 8, !tbaa !17
  store i16 0, ptr %k, align 2, !tbaa !19
  store i16 0, ptr %count, align 2, !tbaa !21
  %5 = getelementptr inbounds %queens__AREC1T, ptr %AREC1, i32 0, i32 5
  %attr.address5 = ptrtoint ptr %count to i64
  store i64 %attr.address5, ptr %5, align 8, !tbaa !23
  store volatile i16 0, ptr %n, align 2, !tbaa !13
  store i16 0, ptr %k, align 2, !tbaa !19
  br label %7

6:                                                ; preds = %15
  store i16 0, ptr %k, align 2, !tbaa !19
  br label %22

7:                                                ; preds = %16, %entry
  %8 = load i16, ptr %k, align 2, !tbaa !19
  %9 = sext i16 %8 to i32
  %10 = getelementptr inbounds [8 x i8], ptr %col, i64 0, i32 %9
  store volatile i8 1, ptr %10, align 1, !tbaa !25
  %11 = load i16, ptr %k, align 2, !tbaa !19
  %12 = add nsw i16 %11, 1
  store i16 %12, ptr %k, align 2, !tbaa !19
  %13 = load i16, ptr %k, align 2, !tbaa !19
  %14 = icmp eq i16 %13, 8
  br i1 %14, label %15, label %16

15:                                               ; preds = %7
  br label %6

16:                                               ; preds = %7
  br label %7

17:                                               ; preds = %35
  call void @queens__generate(ptr nest align 8 %AREC1)
  %18 = load volatile i16, ptr %count, align 2, !tbaa !21
  %19 = icmp eq i16 %18, 92
  %20 = zext i1 %19 to i8
  %21 = call i8 @assert(i8 %20)
  store i8 %21, ptr %ignore, align 1, !tbaa !28
  ret void

22:                                               ; preds = %36, %6
  %23 = load i16, ptr %k, align 2, !tbaa !19
  %24 = sub nsw i16 %23, 7
  %25 = sext i16 %24 to i32
  %26 = sub nsw i32 %25, -7
  %27 = getelementptr inbounds [15 x i8], ptr %up, i64 0, i32 %26
  store volatile i8 1, ptr %27, align 1, !tbaa !30
  %28 = load i16, ptr %k, align 2, !tbaa !19
  %29 = sext i16 %28 to i32
  %30 = getelementptr inbounds [15 x i8], ptr %down, i64 0, i32 %29
  store volatile i8 1, ptr %30, align 1, !tbaa !32
  %31 = load i16, ptr %k, align 2, !tbaa !19
  %32 = add nsw i16 %31, 1
  store i16 %32, ptr %k, align 2, !tbaa !19
  %33 = load i16, ptr %k, align 2, !tbaa !19
  %34 = icmp eq i16 %33, 15
  br i1 %34, label %35, label %36

35:                                               ; preds = %22
  br label %17

36:                                               ; preds = %22
  br label %22
}

; Function Attrs: uwtable
define internal void @queens__generate(ptr nest noalias readonly captures(none) dereferenceable(48) %AREC2F) #0 {
entry:
  %h = alloca i16, align 2
  %0 = getelementptr inbounds %queens__AREC1T, ptr %AREC2F, i32 0, i32 3
  %1 = load i64, ptr %0, align 8, !tbaa !7
  %col = inttoptr i64 %1 to ptr
  %2 = getelementptr inbounds %queens__AREC1T, ptr %AREC2F, i32 0, i32 2
  %3 = load i64, ptr %2, align 8, !tbaa !9
  %up = inttoptr i64 %3 to ptr
  %4 = getelementptr inbounds %queens__AREC1T, ptr %AREC2F, i32 0, i32 1
  %5 = load i64, ptr %4, align 8, !tbaa !17
  %n = inttoptr i64 %5 to ptr
  %6 = getelementptr inbounds %queens__AREC1T, ptr %AREC2F, i32 0, i32 0
  %7 = load i64, ptr %6, align 8, !tbaa !11
  %down = inttoptr i64 %7 to ptr
  %8 = getelementptr inbounds %queens__AREC1T, ptr %AREC2F, i32 0, i32 4
  %9 = load i64, ptr %8, align 8, !tbaa !3
  %x = inttoptr i64 %9 to ptr
  %10 = getelementptr inbounds %queens__AREC1T, ptr %AREC2F, i32 0, i32 5
  %11 = load i64, ptr %10, align 8, !tbaa !23
  %count = inttoptr i64 %11 to ptr
  store i16 0, ptr %h, align 2, !tbaa !34
  br label %13

12:                                               ; preds = %83
  ret void

13:                                               ; preds = %84, %entry
  %14 = load i16, ptr %h, align 2, !tbaa !34
  %15 = sext i16 %14 to i32
  %16 = getelementptr inbounds [8 x i8], ptr %col, i64 0, i32 %15
  %17 = load i16, ptr %n, align 2, !tbaa !13
  %18 = load i16, ptr %h, align 2, !tbaa !34
  %19 = sub nsw i16 %17, %18
  %20 = sext i16 %19 to i32
  %21 = sub nsw i32 %20, -7
  %22 = getelementptr inbounds [15 x i8], ptr %up, i64 0, i32 %21
  %23 = load i8, ptr %16, align 1, !tbaa !25
  %24 = load i8, ptr %22, align 1, !tbaa !30
  %25 = and i8 %23, %24
  %26 = load i16, ptr %n, align 2, !tbaa !13
  %27 = load i16, ptr %h, align 2, !tbaa !34
  %28 = add nsw i16 %26, %27
  %29 = sext i16 %28 to i32
  %30 = getelementptr inbounds [15 x i8], ptr %down, i64 0, i32 %29
  %31 = load i8, ptr %30, align 1, !tbaa !32
  %32 = and i8 %25, %31
  %33 = icmp ne i8 %32, 0
  br i1 %33, label %34, label %57

34:                                               ; preds = %13
  %35 = load i16, ptr %n, align 2, !tbaa !13
  %36 = sext i16 %35 to i32
  %37 = load i16, ptr %h, align 2, !tbaa !34
  %38 = getelementptr inbounds [8 x i16], ptr %x, i64 0, i32 %36
  store i16 %37, ptr %38, align 2, !tbaa !36
  %39 = load i16, ptr %h, align 2, !tbaa !34
  %40 = sext i16 %39 to i32
  %41 = getelementptr inbounds [8 x i8], ptr %col, i64 0, i32 %40
  store i8 0, ptr %41, align 1, !tbaa !25
  %42 = load i16, ptr %n, align 2, !tbaa !13
  %43 = load i16, ptr %h, align 2, !tbaa !34
  %44 = sub nsw i16 %42, %43
  %45 = sext i16 %44 to i32
  %46 = sub nsw i32 %45, -7
  %47 = getelementptr inbounds [15 x i8], ptr %up, i64 0, i32 %46
  store i8 0, ptr %47, align 1, !tbaa !30
  %48 = load i16, ptr %n, align 2, !tbaa !13
  %49 = load i16, ptr %h, align 2, !tbaa !34
  %50 = add nsw i16 %48, %49
  %51 = sext i16 %50 to i32
  %52 = getelementptr inbounds [15 x i8], ptr %down, i64 0, i32 %51
  store i8 0, ptr %52, align 1, !tbaa !32
  %53 = load i16, ptr %n, align 2, !tbaa !13
  %54 = add nsw i16 %53, 1
  store i16 %54, ptr %n, align 2, !tbaa !13
  %55 = load i16, ptr %n, align 2, !tbaa !13
  %56 = icmp eq i16 %55, 8
  br i1 %56, label %62, label %65

57:                                               ; preds = %66, %13
  %58 = load i16, ptr %h, align 2, !tbaa !34
  %59 = add nsw i16 %58, 1
  store i16 %59, ptr %h, align 2, !tbaa !34
  %60 = load i16, ptr %h, align 2, !tbaa !34
  %61 = icmp eq i16 %60, 8
  br i1 %61, label %83, label %84

62:                                               ; preds = %34
  %63 = load i16, ptr %count, align 2, !tbaa !21
  %64 = add nsw i16 %63, 1
  store i16 %64, ptr %count, align 2, !tbaa !21
  br label %66

65:                                               ; preds = %34
  call void @queens__generate(ptr nest align 8 %AREC2F)
  br label %66

66:                                               ; preds = %65, %62
  %67 = load i16, ptr %n, align 2, !tbaa !13
  %68 = sub nsw i16 %67, 1
  store i16 %68, ptr %n, align 2, !tbaa !13
  %69 = load i16, ptr %n, align 2, !tbaa !13
  %70 = load i16, ptr %h, align 2, !tbaa !34
  %71 = add nsw i16 %69, %70
  %72 = sext i16 %71 to i32
  %73 = getelementptr inbounds [15 x i8], ptr %down, i64 0, i32 %72
  store i8 1, ptr %73, align 1, !tbaa !32
  %74 = load i16, ptr %n, align 2, !tbaa !13
  %75 = load i16, ptr %h, align 2, !tbaa !34
  %76 = sub nsw i16 %74, %75
  %77 = sext i16 %76 to i32
  %78 = sub nsw i32 %77, -7
  %79 = getelementptr inbounds [15 x i8], ptr %up, i64 0, i32 %78
  store i8 1, ptr %79, align 1, !tbaa !30
  %80 = load i16, ptr %h, align 2, !tbaa !34
  %81 = sext i16 %80 to i32
  %82 = getelementptr inbounds [8 x i8], ptr %col, i64 0, i32 %81
  store i8 1, ptr %82, align 1, !tbaa !25
  br label %57

83:                                               ; preds = %57
  br label %12

84:                                               ; preds = %57
  br label %13
}

; Function Attrs: uwtable
declare i8 @assert(i8) #0

attributes #0 = { uwtable "target-cpu"="x86-64" }

!llvm.module.flags = !{!0, !1, !2}

!0 = !{i32 8, !"PIC Level", i32 2}
!1 = !{i32 7, !"PIE Level", i32 2}
!2 = !{i32 7, !"uwtable", i32 2}
!3 = !{!4, !4, i64 0, i64 8}
!4 = !{!5, i64 8, !"system__address#T4"}
!5 = !{!6, i64 8, !"system__address#TN"}
!6 = !{!"Ada Root"}
!7 = !{!8, !8, i64 0, i64 8}
!8 = !{!5, i64 8, !"system__address#T3"}
!9 = !{!10, !10, i64 0, i64 8}
!10 = !{!5, i64 8, !"system__address#T2"}
!11 = !{!12, !12, i64 0, i64 8}
!12 = !{!5, i64 8, !"system__address#T0"}
!13 = !{!14, !14, i64 0, i64 2}
!14 = !{!15, i64 2, !"short_integer#T24"}
!15 = !{!16, i64 2, !"short_integer#TN"}
!16 = !{!6, i64 2, !"short_integerB#TN"}
!17 = !{!18, !18, i64 0, i64 8}
!18 = !{!5, i64 8, !"system__address#T1"}
!19 = !{!20, !20, i64 0, i64 2}
!20 = !{!15, i64 2, !"short_integer#T25"}
!21 = !{!22, !22, i64 0, i64 2}
!22 = !{!15, i64 2, !"short_integer#T26"}
!23 = !{!24, !24, i64 0, i64 8}
!24 = !{!5, i64 8, !"system__address#T5"}
!25 = !{!26, !26, i64 0, i64 1}
!26 = !{!27, i64 1, !"boolean#T12"}
!27 = !{!6, i64 1, !"boolean#TN"}
!28 = !{!29, !29, i64 0, i64 1}
!29 = !{!27, i64 1, !"boolean#T7"}
!30 = !{!31, !31, i64 0, i64 1}
!31 = !{!27, i64 1, !"boolean#T16"}
!32 = !{!33, !33, i64 0, i64 1}
!33 = !{!27, i64 1, !"boolean#T20"}
!34 = !{!35, !35, i64 0, i64 2}
!35 = !{!15, i64 2, !"short_integer#T27"}
!36 = !{!37, !37, i64 0, i64 2}
!37 = !{!15, i64 2, !"short_integer#T8"}
