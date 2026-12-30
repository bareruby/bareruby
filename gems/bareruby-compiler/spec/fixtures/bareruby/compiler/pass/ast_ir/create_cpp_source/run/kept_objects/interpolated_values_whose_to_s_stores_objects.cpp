#include <cstdint>
#include "nilable.hpp"
#include "string.hpp"
#include "moving.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
const ::BareRuby::String string_34{"tag", 3};
const ::BareRuby::String string_44{" ", 1};
}

namespace BareRuby::aot {
struct Tag_1;
struct Link_2;
struct Object {};
struct Tag_1 {
  int32_t count{};
};
struct Link_2 : ::BareRuby::moving::Movable {
  int32_t value{};
  ::BareRuby::aot::Link_2* older{};
};
::BareRuby::aot::Link_2* links_11{};
void visit_references(Link_2& object) {
  ::BareRuby::moving::visit(object.older);
}
struct Storages_12 : ::BareRuby::moving::Movable {} storages_12{};
void visit_references(Storages_12&) {
  ::BareRuby::moving::visit(links_11);
}
::BareRuby::aot::Tag_1* new_3(::BareRuby::aot::Tag_1*, int32_t);
::BareRuby::aot::Link_2* new_4(::BareRuby::aot::Link_2*, int32_t, ::BareRuby::aot::Link_2*);
int32_t value_5(::BareRuby::aot::Link_2*);
::BareRuby::aot::Link_2* older_6(::BareRuby::aot::Link_2*);
::BareRuby::aot::Link_2* initialize_7(::BareRuby::aot::Link_2*, int32_t, ::BareRuby::aot::Link_2*);
int32_t initialize_8(::BareRuby::aot::Tag_1*, int32_t);
void add_9(::BareRuby::aot::Tag_1*, int32_t);
::BareRuby::String* to_s_10(::BareRuby::aot::Tag_1*);
::BareRuby::aot::Tag_1* new_3(::BareRuby::aot::Tag_1* region_13, int32_t forwarded_14) {
  *region_13 = ::BareRuby::aot::Tag_1{};
  ::BareRuby::aot::initialize_8(region_13, forwarded_14);
  return region_13;
}
::BareRuby::aot::Link_2* new_4(::BareRuby::aot::Link_2* region_15, int32_t forwarded_16, ::BareRuby::aot::Link_2* forwarded_17) {
  *region_15 = ::BareRuby::aot::Link_2{};
  ::BareRuby::aot::initialize_7(region_15, forwarded_16, forwarded_17);
  return region_15;
}
int32_t value_5(::BareRuby::aot::Link_2* self_18) {
  return self_18->value;
}
::BareRuby::aot::Link_2* older_6(::BareRuby::aot::Link_2* self_19) {
  return self_19->older;
}
::BareRuby::aot::Link_2* initialize_7(::BareRuby::aot::Link_2* self_20, int32_t value_21, ::BareRuby::aot::Link_2* older_22) {
  self_20->value = value_21;
  return ((::BareRuby::moving::hold(self_20), self_20->older = older_22));
}
int32_t initialize_8(::BareRuby::aot::Tag_1* self_23, int32_t count_24) {
  return (self_23->count = count_24);
}
void add_9(::BareRuby::aot::Tag_1* self_25, int32_t count_26) {
  ::BareRuby::moving::Room region_28{};
  ::BareRuby::aot::Link_2 region_27{};
  ::BareRuby::aot::Link_2* arg_29{};
  ::BareRuby::moving::Frame frame_30{&region_27, &region_28};
  if (::BareRuby::Integer::same(count_26, 0)) {
    ::BareRuby::moving::leave({&region_27, region_28}, &::BareRuby::aot::storages_12);
    return;
  }
  links_11 = (arg_29 = links_11, ::BareRuby::aot::new_4(&region_27, count_26, arg_29));
  ::BareRuby::aot::add_9(self_25, ::BareRuby::Integer::minus(count_26, 1));
  if (region_28.small()) region_28.start = __builtin_alloca(region_28.grow());
  ::BareRuby::moving::receive(region_28);
  ::BareRuby::moving::leave({&region_27, region_28}, &::BareRuby::aot::storages_12);
  return;
}
::BareRuby::String* to_s_10(::BareRuby::aot::Tag_1* self_31) {
  ::BareRuby::moving::Room region_33{};
  ::BareRuby::String* value_32{};
  ::BareRuby::moving::Frame frame_35{&region_33};
  ::BareRuby::aot::add_9(self_31, self_31->count);
  if (region_33.small()) region_33.start = __builtin_alloca(region_33.grow());
  ::BareRuby::moving::receive(region_33);
  value_32 = const_cast<::BareRuby::String*>(&::BareRuby::aot::string_34);
  ::BareRuby::moving::leave({region_33}, &::BareRuby::aot::storages_12);
  return value_32;
}
}
namespace BareRuby::moving {
void drop_holders() { drop<::BareRuby::aot::Link_2>(); }
void detach_holders() { detach<::BareRuby::aot::Link_2>(); }
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::moving::Room region_43{};
    ::BareRuby::moving::Room region_48{};
    ::BareRuby::aot::Object* self_36{&main_object};
    ::BareRuby::aot::Link_2* link_37{};
    ::BareRuby::String* arg_39{};
    ::BareRuby::aot::Tag_1* value_40{};
    ::BareRuby::aot::Tag_1 region_41{};
    ::BareRuby::String* text_42{};
    ::BareRuby::aot::Tag_1* value_45{};
    ::BareRuby::aot::Tag_1 region_46{};
    ::BareRuby::String* text_47{};
    std::array<const ::BareRuby::String*, 3> parts_49{};
    void* bytes_50{};
    ::BareRuby::String region_38{};
    ::BareRuby::aot::links_11 = nullptr;
    value_40 = ::BareRuby::aot::new_3(&region_41, 3);
    text_42 = ::BareRuby::aot::to_s_10(value_40);
    if (region_43.small()) region_43.start = __builtin_alloca(region_43.grow());
    ::BareRuby::moving::receive(region_43);
    value_45 = ::BareRuby::aot::new_3(&region_46, 2);
    text_47 = ::BareRuby::aot::to_s_10(value_45);
    if (region_48.small()) region_48.start = __builtin_alloca(region_48.grow());
    ::BareRuby::moving::receive(region_48);
    parts_49 = {text_42, &::BareRuby::aot::string_44, text_47};
    bytes_50 = __builtin_alloca(::BareRuby::joined_length(parts_49));
    region_38 = ::BareRuby::join(parts_49, bytes_50);
    arg_39 = &region_38;
    ::BareRuby::Object::show(arg_39);
    link_37 = ::BareRuby::aot::links_11;
    while (link_37 != nullptr) {
      ::BareRuby::Object::print(::BareRuby::aot::value_5(link_37));
      link_37 = ::BareRuby::aot::older_6(link_37);
    }
  }
}
