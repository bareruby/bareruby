#include <cstdint>
#include <exception>
#include "nilable.hpp"
#include "array.hpp"
#include "moving.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Pair_1;
struct Range_2;
struct Object {};
struct Pair_1 : ::BareRuby::moving::Movable {
  ::BareRuby::Array<int32_t>* numbers{};
  ::BareRuby::aot::Range_2* span{};
};
struct Range_2 : ::BareRuby::moving::Movable {
  int32_t begin{};
  int32_t end{};
  bool exclude_end{};
};
void visit_references(Pair_1& object) {
  ::BareRuby::moving::visit(object.numbers);
  ::BareRuby::moving::visit(object.span);
}
void visit_references(Range_2&) {
}
::BareRuby::aot::Pair_1* new_3(::BareRuby::aot::Pair_1*, ::BareRuby::Array<int32_t>*, ::BareRuby::aot::Range_2*);
::BareRuby::aot::Pair_1* new_4(::BareRuby::aot::Pair_1*, ::BareRuby::Array<int32_t>*, ::BareRuby::aot::Range_2*);
::BareRuby::aot::Pair_1* aref_5(::BareRuby::Array<::BareRuby::aot::Pair_1*>*, int32_t);
::BareRuby::Nilable<int32_t> aref_6(::BareRuby::Array<int32_t>*, int32_t);
int32_t begin_7(::BareRuby::aot::Range_2*);
int32_t end_8(::BareRuby::aot::Range_2*);
::BareRuby::Array<int32_t>* numbers_9(::BareRuby::aot::Pair_1*);
::BareRuby::aot::Range_2* span_10(::BareRuby::aot::Pair_1*);
::BareRuby::aot::Range_2* initialize_11(::BareRuby::aot::Pair_1*, ::BareRuby::Array<int32_t>*, ::BareRuby::aot::Range_2*);
::BareRuby::aot::Range_2* initialize_12(::BareRuby::aot::Pair_1*, ::BareRuby::Array<int32_t>*, ::BareRuby::aot::Range_2*);
::BareRuby::Array<::BareRuby::aot::Pair_1*>* pairs_13(::BareRuby::aot::Object*, ::BareRuby::ArrayRegion<::BareRuby::aot::Pair_1*, 2>*, ::BareRuby::aot::Pair_1*, ::BareRuby::ArrayRegion<int32_t, 2>*, ::BareRuby::aot::Range_2*, int32_t);
::BareRuby::aot::Range_2* span_14(::BareRuby::aot::Object*, ::BareRuby::aot::Range_2*, int32_t);
::BareRuby::aot::Pair_1* new_3(::BareRuby::aot::Pair_1* region_15, ::BareRuby::Array<int32_t>* forwarded_16, ::BareRuby::aot::Range_2* forwarded_17) {
  *region_15 = ::BareRuby::aot::Pair_1{};
  ::BareRuby::aot::initialize_11(region_15, forwarded_16, forwarded_17);
  return region_15;
}
::BareRuby::aot::Pair_1* new_4(::BareRuby::aot::Pair_1* region_18, ::BareRuby::Array<int32_t>* forwarded_19, ::BareRuby::aot::Range_2* forwarded_20) {
  *region_18 = ::BareRuby::aot::Pair_1{};
  ::BareRuby::aot::initialize_12(region_18, forwarded_19, forwarded_20);
  return region_18;
}
::BareRuby::aot::Pair_1* aref_5(::BareRuby::Array<::BareRuby::aot::Pair_1*>* self_21, int32_t index_22) {
  ::BareRuby::aot::Pair_1** element_23{};
  return (element_23 = self_21->at(index_22), element_23 != nullptr ? *element_23 : nullptr);
}
::BareRuby::Nilable<int32_t> aref_6(::BareRuby::Array<int32_t>* self_24, int32_t index_25) {
  int32_t* element_26{};
  return (element_26 = self_24->at(index_25), element_26 != nullptr ? ::BareRuby::Nilable<int32_t>{true, *element_26} : ::BareRuby::Nilable<int32_t>{});
}
int32_t begin_7(::BareRuby::aot::Range_2* self_27) {
  return self_27->begin;
}
int32_t end_8(::BareRuby::aot::Range_2* self_28) {
  return self_28->end;
}
::BareRuby::Array<int32_t>* numbers_9(::BareRuby::aot::Pair_1* self_29) {
  return self_29->numbers;
}
::BareRuby::aot::Range_2* span_10(::BareRuby::aot::Pair_1* self_30) {
  return self_30->span;
}
::BareRuby::aot::Range_2* initialize_11(::BareRuby::aot::Pair_1* self_31, ::BareRuby::Array<int32_t>* numbers_32, ::BareRuby::aot::Range_2* span_33) {
  self_31->numbers = numbers_32;
  return (self_31->span = span_33);
}
::BareRuby::aot::Range_2* initialize_12(::BareRuby::aot::Pair_1* self_34, ::BareRuby::Array<int32_t>* numbers_35, ::BareRuby::aot::Range_2* span_36) {
  self_34->numbers = numbers_35;
  ::BareRuby::moving::hold(self_34);
  return ((::BareRuby::moving::hold(self_34), self_34->span = span_36));
}
::BareRuby::Array<::BareRuby::aot::Pair_1*>* pairs_13(::BareRuby::aot::Object* self_37, ::BareRuby::ArrayRegion<::BareRuby::aot::Pair_1*, 2>* region_38, ::BareRuby::aot::Pair_1* region_39, ::BareRuby::ArrayRegion<int32_t, 2>* region_40, ::BareRuby::aot::Range_2* region_41, int32_t count_42) {
  ::BareRuby::moving::Room region_52{};
  ::BareRuby::Array<::BareRuby::aot::Pair_1*>* below_43{};
  ::BareRuby::Array<::BareRuby::aot::Pair_1*>* value_44{};
  ::BareRuby::ArrayRegion<::BareRuby::aot::Pair_1*, 2> region_45{};
  ::BareRuby::aot::Pair_1 region_46{};
  ::BareRuby::Array<::BareRuby::aot::Pair_1*>* value_49{};
  ::BareRuby::Array<int32_t>* arg_50{};
  ::BareRuby::aot::Range_2* arg_51{};
  ::BareRuby::Array<::BareRuby::aot::Pair_1*>* received_53{};
  ::BareRuby::Array<int32_t>* arg_54{};
  ::BareRuby::aot::Range_2* arg_55{};
  ::BareRuby::aot::Pair_1* arg_56{};
  ::BareRuby::aot::Pair_1* arg_57{};
  ::BareRuby::moving::Frame frame_58{&region_45, &region_46, &region_52};
  ::BareRuby::ArrayRegion<int32_t, 2> region_47{};
  ::BareRuby::aot::Range_2 region_48{};
  if (::BareRuby::Integer::same(count_42, 0)) {
    value_49 = region_38->assign({(arg_50 = region_40->assign({count_42, 5}), arg_51 = &(*region_41 = ::BareRuby::aot::Range_2{{}, count_42, 9, false}), ::BareRuby::aot::new_3(region_39, arg_50, arg_51)), nullptr});
    ::BareRuby::moving::leave({region_52, &region_45, &region_46, &region_47, &region_48}, value_49);
    return value_49;
  }
  received_53 = ::BareRuby::aot::pairs_13(self_37, region_38, region_39, region_40, region_41, ::BareRuby::Integer::minus(count_42, 1));
  if (region_52.small()) region_52.start = __builtin_alloca(region_52.grow());
  ::BareRuby::moving::receive(region_52, received_53);
  below_43 = received_53;
  value_44 = (arg_56 = (arg_54 = region_47.assign({count_42, 6}), arg_55 = &(region_48 = ::BareRuby::aot::Range_2{{}, ::BareRuby::Integer::plus(count_42, 1), 20, true}), ::BareRuby::aot::new_4(&region_46, arg_54, arg_55)), arg_57 = ::BareRuby::aot::aref_5(below_43, 0), ::BareRuby::moving::hold(region_45.assign({arg_56, arg_57})));
  ::BareRuby::moving::leave({region_52, &region_45, &region_46, &region_47, &region_48}, value_44);
  return value_44;
}
::BareRuby::aot::Range_2* span_14(::BareRuby::aot::Object* self_59, ::BareRuby::aot::Range_2* region_60, int32_t count_61) {
  if (::BareRuby::Integer::same(count_61, 0)) {
    return &(*region_60 = ::BareRuby::aot::Range_2{{}, 1, 3, false});
  } else {
    return ::BareRuby::aot::span_14(self_59, region_60, ::BareRuby::Integer::minus(count_61, 1));
  }
}
}
namespace BareRuby::moving {
void drop_holders() { drop<::BareRuby::aot::Pair_1>(); drop<::BareRuby::Array<::BareRuby::aot::Pair_1*>>(); }
void detach_holders() { detach<::BareRuby::aot::Pair_1>(); detach<::BareRuby::Array<::BareRuby::aot::Pair_1*>>(); }
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::moving::Room region_76{};
    ::BareRuby::aot::Object* self_62{&main_object};
    ::BareRuby::Array<::BareRuby::aot::Pair_1*>* all_63{};
    ::BareRuby::aot::Pair_1* first_64{};
    ::BareRuby::aot::Pair_1* second_65{};
    ::BareRuby::Array<int32_t>* numbers_66{};
    ::BareRuby::aot::Range_2* ends_67{};
    ::BareRuby::Array<int32_t>* others_68{};
    ::BareRuby::aot::Range_2* last_69{};
    ::BareRuby::Array<::BareRuby::aot::Pair_1*>* received_75{};
    ::BareRuby::Nilable<int32_t> arg_77{};
    ::BareRuby::Nilable<int32_t> arg_78{};
    int32_t arg_79{};
    int32_t arg_80{};
    ::BareRuby::Nilable<int32_t> arg_81{};
    ::BareRuby::Nilable<int32_t> arg_82{};
    int32_t arg_83{};
    int32_t arg_84{};
    ::BareRuby::ArrayRegion<::BareRuby::aot::Pair_1*, 2> region_70{};
    ::BareRuby::aot::Pair_1 region_71{};
    ::BareRuby::ArrayRegion<int32_t, 2> region_72{};
    ::BareRuby::aot::Range_2 region_73{};
    ::BareRuby::aot::Range_2 region_74{};
    received_75 = ::BareRuby::aot::pairs_13(self_62, &region_70, &region_71, &region_72, &region_73, 2);
    if (region_76.small()) region_76.start = __builtin_alloca(region_76.grow());
    ::BareRuby::moving::receive(region_76, received_75);
    all_63 = received_75;
    first_64 = ::BareRuby::aot::aref_5(all_63, 0);
    second_65 = ::BareRuby::aot::aref_5(all_63, 1);
    if (first_64 != nullptr) {
      numbers_66 = ::BareRuby::aot::numbers_9(first_64);
      ::BareRuby::Object::show((arg_77 = ::BareRuby::aot::aref_6(numbers_66, 0), arg_78 = ::BareRuby::aot::aref_6(numbers_66, 1), (arg_77.present ? static_cast<void>(0) : std::terminate()), (arg_78.present ? ::BareRuby::Integer::plus(arg_77.value, arg_78.value) : (std::terminate(), int32_t{}))));
      ends_67 = ::BareRuby::aot::span_10(first_64);
      ::BareRuby::Object::show((arg_79 = ::BareRuby::aot::begin_7(ends_67), arg_80 = ::BareRuby::aot::end_8(ends_67), ::BareRuby::Integer::plus(arg_79, arg_80)));
    }
    if (second_65 != nullptr) {
      others_68 = ::BareRuby::aot::numbers_9(second_65);
      ::BareRuby::Object::show((arg_81 = ::BareRuby::aot::aref_6(others_68, 0), arg_82 = ::BareRuby::aot::aref_6(others_68, 1), (arg_81.present ? static_cast<void>(0) : std::terminate()), (arg_82.present ? ::BareRuby::Integer::plus(arg_81.value, arg_82.value) : (std::terminate(), int32_t{}))));
    }
    last_69 = ::BareRuby::aot::span_14(self_62, &region_74, 2);
    ::BareRuby::Object::show((arg_83 = ::BareRuby::aot::begin_7(last_69), arg_84 = ::BareRuby::aot::end_8(last_69), ::BareRuby::Integer::plus(arg_83, arg_84)));
  }
}
