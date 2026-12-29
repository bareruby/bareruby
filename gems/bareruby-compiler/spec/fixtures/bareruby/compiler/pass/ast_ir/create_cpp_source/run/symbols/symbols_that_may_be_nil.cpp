#include <cstdint>
#include "nilable.hpp"
#include "array.hpp"
#include "symbol_table.hpp"
#include "main.native.hpp"

const ::BareRuby::SymbolName BareRuby::symbol_names[] = {
  {"", 0},
  {"low", 3},
  {"none", 4},
  {"high", 4},
  {"on", 2},
  {"first", 5},
  {"last", 4},
};

namespace BareRuby::aot {
struct Memo_1;
struct Object {};
struct Memo_1 {
  uint32_t mode{};
};
::BareRuby::aot::Memo_1* new_2(::BareRuby::aot::Memo_1*, uint32_t);
::BareRuby::aot::Memo_1* new_3(::BareRuby::aot::Memo_1*);
uint32_t aref_4(::BareRuby::Array<uint32_t>*, int32_t);
uint32_t initialize_5(::BareRuby::aot::Memo_1*, uint32_t);
void initialize_6(::BareRuby::aot::Memo_1*);
uint32_t mode_7(::BareRuby::aot::Memo_1*);
uint32_t low_8(::BareRuby::aot::Object*, bool);
uint32_t mode_of_9(::BareRuby::aot::Object*, uint32_t);
uint32_t mode_of_10(::BareRuby::aot::Object*);
::BareRuby::aot::Memo_1* new_2(::BareRuby::aot::Memo_1* region_11, uint32_t forwarded_12) {
  *region_11 = ::BareRuby::aot::Memo_1{};
  ::BareRuby::aot::initialize_5(region_11, forwarded_12);
  return region_11;
}
::BareRuby::aot::Memo_1* new_3(::BareRuby::aot::Memo_1* region_13) {
  *region_13 = ::BareRuby::aot::Memo_1{};
  ::BareRuby::aot::initialize_6(region_13);
  return region_13;
}
uint32_t aref_4(::BareRuby::Array<uint32_t>* self_14, int32_t index_15) {
  uint32_t* element_16{};
  return (element_16 = self_14->at(index_15), element_16 != nullptr ? *element_16 : uint32_t{});
}
uint32_t initialize_5(::BareRuby::aot::Memo_1* self_17, uint32_t mode_18) {
  return (self_17->mode = mode_18);
}
void initialize_6(::BareRuby::aot::Memo_1* self_19) {
}
uint32_t mode_7(::BareRuby::aot::Memo_1* self_20) {
  return self_20->mode;
}
uint32_t low_8(::BareRuby::aot::Object* self_21, bool wanted_22) {
  if (wanted_22) {
    return 1u;
  } else {
    return uint32_t{};
  }
}
uint32_t mode_of_9(::BareRuby::aot::Object* self_23, uint32_t symbol_24) {
  ::BareRuby::aot::Memo_1 region_25{};
  uint32_t left_26{};
  if ((left_26 = ::BareRuby::aot::mode_7(::BareRuby::aot::new_2(&region_25, symbol_24))) != 0) {
    return left_26;
  } else {
    return 2u;
  }
}
uint32_t mode_of_10(::BareRuby::aot::Object* self_27) {
  ::BareRuby::aot::Memo_1 region_28{};
  uint32_t left_29{};
  if ((left_29 = ::BareRuby::aot::mode_7(::BareRuby::aot::new_3(&region_28))) != 0) {
    return left_29;
  } else {
    return 2u;
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_30{&main_object};
    ::BareRuby::Array<uint32_t>* list_31{};
    uint32_t last_32{};
    uint32_t left_34{};
    uint32_t left_35{};
    uint32_t left_36{};
    uint32_t left_37{};
    ::BareRuby::ArrayRegion<uint32_t, 2> region_33{};
    ::BareRuby::Object::show(((left_34 = ::BareRuby::aot::low_8(self_30, true)) != 0 ? left_34 : 3u));
    ::BareRuby::Object::show(((left_35 = ::BareRuby::aot::low_8(self_30, false)) != 0 ? left_35 : 3u));
    ::BareRuby::Object::show(::BareRuby::aot::mode_of_9(self_30, 4u));
    ::BareRuby::Object::show(::BareRuby::aot::mode_of_10(self_30));
    list_31 = region_33.assign({5u, uint32_t{}});
    ::BareRuby::Object::show(((left_36 = ::BareRuby::aot::aref_4(list_31, 0)) != 0 ? left_36 : 2u));
    ::BareRuby::Object::show(((left_37 = ::BareRuby::aot::aref_4(list_31, 1)) != 0 ? left_37 : 2u));
    last_32 = uint32_t{};
    last_32 = 6u;
    ::BareRuby::Object::show(last_32);
    last_32 = uint32_t{};
    last_32 = ::BareRuby::aot::low_8(self_30, true);
    if (last_32 != 0) {
      ::BareRuby::Object::show(last_32);
    }
  }
}
