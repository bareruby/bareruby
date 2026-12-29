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
  ::BareRuby::Array<int32_t>* arg_18{};
  ::BareRuby::aot::Range_2* arg_19{};
  arg_18 = forwarded_16;
  arg_19 = forwarded_17;
  *region_15 = ::BareRuby::aot::Pair_1{};
  ::BareRuby::aot::initialize_11(region_15, arg_18, arg_19);
  return region_15;
}
::BareRuby::aot::Pair_1* new_4(::BareRuby::aot::Pair_1* region_20, ::BareRuby::Array<int32_t>* forwarded_21, ::BareRuby::aot::Range_2* forwarded_22) {
  ::BareRuby::Array<int32_t>* arg_23{};
  ::BareRuby::aot::Range_2* arg_24{};
  arg_23 = forwarded_21;
  arg_24 = forwarded_22;
  *region_20 = ::BareRuby::aot::Pair_1{};
  ::BareRuby::aot::initialize_12(region_20, arg_23, arg_24);
  return region_20;
}
::BareRuby::aot::Pair_1* aref_5(::BareRuby::Array<::BareRuby::aot::Pair_1*>* self_25, int32_t index_26) {
  ::BareRuby::aot::Pair_1** element_27{};
  return (element_27 = self_25->at(index_26), element_27 != nullptr ? *element_27 : nullptr);
}
::BareRuby::Nilable<int32_t> aref_6(::BareRuby::Array<int32_t>* self_28, int32_t index_29) {
  int32_t* element_30{};
  return (element_30 = self_28->at(index_29), element_30 != nullptr ? ::BareRuby::Nilable<int32_t>{true, *element_30} : ::BareRuby::Nilable<int32_t>{});
}
int32_t begin_7(::BareRuby::aot::Range_2* self_31) {
  return self_31->begin;
}
int32_t end_8(::BareRuby::aot::Range_2* self_32) {
  return self_32->end;
}
::BareRuby::Array<int32_t>* numbers_9(::BareRuby::aot::Pair_1* self_33) {
  return self_33->numbers;
}
::BareRuby::aot::Range_2* span_10(::BareRuby::aot::Pair_1* self_34) {
  return self_34->span;
}
::BareRuby::aot::Range_2* initialize_11(::BareRuby::aot::Pair_1* self_35, ::BareRuby::Array<int32_t>* numbers_36, ::BareRuby::aot::Range_2* span_37) {
  self_35->numbers = numbers_36;
  return (self_35->span = span_37);
}
::BareRuby::aot::Range_2* initialize_12(::BareRuby::aot::Pair_1* self_38, ::BareRuby::Array<int32_t>* numbers_39, ::BareRuby::aot::Range_2* span_40) {
  self_38->numbers = numbers_39;
  ::BareRuby::moving::hold(self_38);
  return ((::BareRuby::moving::hold(self_38), self_38->span = span_40));
}
::BareRuby::Array<::BareRuby::aot::Pair_1*>* pairs_13(::BareRuby::aot::Object* self_41, ::BareRuby::ArrayRegion<::BareRuby::aot::Pair_1*, 2>* region_42, ::BareRuby::aot::Pair_1* region_43, ::BareRuby::ArrayRegion<int32_t, 2>* region_44, ::BareRuby::aot::Range_2* region_45, int32_t count_46) {
  ::BareRuby::moving::Room region_56{};
  ::BareRuby::Array<::BareRuby::aot::Pair_1*>* below_47{};
  ::BareRuby::Array<::BareRuby::aot::Pair_1*>* value_48{};
  ::BareRuby::ArrayRegion<::BareRuby::aot::Pair_1*, 2> region_49{};
  ::BareRuby::aot::Pair_1 region_50{};
  ::BareRuby::Array<::BareRuby::aot::Pair_1*>* value_53{};
  ::BareRuby::Array<int32_t>* arg_54{};
  ::BareRuby::aot::Range_2* arg_55{};
  ::BareRuby::Array<::BareRuby::aot::Pair_1*>* received_57{};
  ::BareRuby::Array<int32_t>* arg_58{};
  ::BareRuby::aot::Range_2* arg_59{};
  ::BareRuby::aot::Pair_1* arg_60{};
  ::BareRuby::aot::Pair_1* arg_61{};
  ::BareRuby::moving::Frame frame_62{{&region_49, &region_50}, {&region_56}};
  ::BareRuby::ArrayRegion<int32_t, 2> region_51{};
  ::BareRuby::aot::Range_2 region_52{};
  if (::BareRuby::Integer::same(count_46, 0)) {
    value_53 = region_42->assign({(arg_54 = region_44->assign({count_46, 5}), arg_55 = &(*region_45 = ::BareRuby::aot::Range_2{{}, count_46, 9, false}), ::BareRuby::aot::new_3(region_43, arg_54, arg_55)), nullptr});
    ::BareRuby::moving::leave({region_56, &region_49, &region_50, &region_51, &region_52}, value_53);
    return value_53;
  }
  received_57 = ::BareRuby::aot::pairs_13(self_41, region_42, region_43, region_44, region_45, ::BareRuby::Integer::minus(count_46, 1));
  if (region_56.small()) region_56.start = __builtin_alloca(region_56.grow());
  ::BareRuby::moving::receive(region_56, received_57);
  below_47 = received_57;
  value_48 = (arg_60 = (arg_58 = region_51.assign({count_46, 6}), arg_59 = &(region_52 = ::BareRuby::aot::Range_2{{}, ::BareRuby::Integer::plus(count_46, 1), 20, true}), ::BareRuby::aot::new_4(&region_50, arg_58, arg_59)), arg_61 = ::BareRuby::aot::aref_5(below_47, 0), ::BareRuby::moving::hold(region_49.assign({arg_60, arg_61})));
  ::BareRuby::moving::leave({region_56, &region_49, &region_50, &region_51, &region_52}, value_48);
  return value_48;
}
::BareRuby::aot::Range_2* span_14(::BareRuby::aot::Object* self_63, ::BareRuby::aot::Range_2* region_64, int32_t count_65) {
  if (::BareRuby::Integer::same(count_65, 0)) {
    return &(*region_64 = ::BareRuby::aot::Range_2{{}, 1, 3, false});
  } else {
    return ::BareRuby::aot::span_14(self_63, region_64, ::BareRuby::Integer::minus(count_65, 1));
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
    ::BareRuby::moving::Room region_80{};
    ::BareRuby::aot::Object* self_66{&main_object};
    ::BareRuby::Array<::BareRuby::aot::Pair_1*>* all_67{};
    ::BareRuby::aot::Pair_1* first_68{};
    ::BareRuby::aot::Pair_1* second_69{};
    ::BareRuby::Array<int32_t>* numbers_70{};
    ::BareRuby::aot::Range_2* ends_71{};
    ::BareRuby::Array<int32_t>* others_72{};
    ::BareRuby::aot::Range_2* last_73{};
    ::BareRuby::Array<::BareRuby::aot::Pair_1*>* received_79{};
    ::BareRuby::Array<int32_t>* arg_81{};
    ::BareRuby::Nilable<int32_t> arg_82{};
    ::BareRuby::Array<int32_t>* arg_83{};
    ::BareRuby::Nilable<int32_t> arg_84{};
    ::BareRuby::aot::Range_2* arg_85{};
    int32_t arg_86{};
    ::BareRuby::aot::Range_2* arg_87{};
    int32_t arg_88{};
    ::BareRuby::Array<int32_t>* arg_89{};
    ::BareRuby::Nilable<int32_t> arg_90{};
    ::BareRuby::Array<int32_t>* arg_91{};
    ::BareRuby::Nilable<int32_t> arg_92{};
    int32_t arg_93{};
    int32_t arg_94{};
    ::BareRuby::ArrayRegion<::BareRuby::aot::Pair_1*, 2> region_74{};
    ::BareRuby::aot::Pair_1 region_75{};
    ::BareRuby::ArrayRegion<int32_t, 2> region_76{};
    ::BareRuby::aot::Range_2 region_77{};
    ::BareRuby::aot::Range_2 region_78{};
    received_79 = ::BareRuby::aot::pairs_13(self_66, &region_74, &region_75, &region_76, &region_77, 2);
    if (region_80.small()) region_80.start = __builtin_alloca(region_80.grow());
    ::BareRuby::moving::receive(region_80, received_79);
    all_67 = received_79;
    first_68 = ::BareRuby::aot::aref_5(all_67, 0);
    second_69 = ::BareRuby::aot::aref_5(all_67, 1);
    if (first_68 != nullptr) {
      numbers_70 = ::BareRuby::aot::numbers_9(first_68);
      ::BareRuby::Object::show((arg_82 = (arg_81 = numbers_70, (arg_81 != nullptr ? static_cast<void>(0) : std::terminate()), ::BareRuby::aot::aref_6(arg_81, 0)), arg_84 = (arg_83 = numbers_70, (arg_83 != nullptr ? static_cast<void>(0) : std::terminate()), ::BareRuby::aot::aref_6(arg_83, 1)), (arg_82.present ? static_cast<void>(0) : std::terminate()), (arg_84.present ? ::BareRuby::Integer::plus(arg_82.value, arg_84.value) : (std::terminate(), int32_t{}))));
      ends_71 = ::BareRuby::aot::span_10(first_68);
      ::BareRuby::Object::show((arg_86 = (arg_85 = ends_71, (arg_85 != nullptr ? static_cast<void>(0) : std::terminate()), ::BareRuby::aot::begin_7(arg_85)), arg_88 = (arg_87 = ends_71, (arg_87 != nullptr ? static_cast<void>(0) : std::terminate()), ::BareRuby::aot::end_8(arg_87)), ::BareRuby::Integer::plus(arg_86, arg_88)));
    }
    if (second_69 != nullptr) {
      others_72 = ::BareRuby::aot::numbers_9(second_69);
      ::BareRuby::Object::show((arg_90 = (arg_89 = others_72, (arg_89 != nullptr ? static_cast<void>(0) : std::terminate()), ::BareRuby::aot::aref_6(arg_89, 0)), arg_92 = (arg_91 = others_72, (arg_91 != nullptr ? static_cast<void>(0) : std::terminate()), ::BareRuby::aot::aref_6(arg_91, 1)), (arg_90.present ? static_cast<void>(0) : std::terminate()), (arg_92.present ? ::BareRuby::Integer::plus(arg_90.value, arg_92.value) : (std::terminate(), int32_t{}))));
    }
    last_73 = ::BareRuby::aot::span_14(self_66, &region_78, 2);
    ::BareRuby::Object::show((arg_93 = ::BareRuby::aot::begin_7(last_73), arg_94 = ::BareRuby::aot::end_8(last_73), ::BareRuby::Integer::plus(arg_93, arg_94)));
  }
}
