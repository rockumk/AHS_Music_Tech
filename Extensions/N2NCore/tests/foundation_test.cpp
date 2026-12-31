#include "../src/foundation.hpp"
#include <cstdio>
#define CHECK(expr) do { if(!(expr)) { std::fprintf(stderr,"Failed %s\n",#expr); return 1; } } while(false)

int main() {
    using n2n::describe;
    CHECK(describe("Effects/N2N Cell FX.jsfx","Custom","-Instance ID").key=="cell-fx");
    CHECK(describe("Effects/N2N SoundGrid.jsfx","Custom","-Instance ID").key=="soundgrid");
    CHECK(describe("Effects\\N2N Step.jsfx","Custom","-Instance ID").key=="step");
    CHECK(!describe("Other.jsfx","JS: N2N Step","Instance ID"));
    CHECK(!describe("Other.vst","Other","N2N/1/x/1/a"));
    CHECK(!describe("Other.jsfx","","N2N/2/x/1/a"));
    CHECK(!describe("Other.jsfx","","N2N/1/x/1/a,"));
    CHECK(!describe("Other.jsfx","","N2N/1/x\t/1/a"));
    CHECK(describe("Other.jsfx","","-N2N/1/X/1/A,B").capabilities=="slot,a,b");
    n2n::Sessions<int> tabs;
    CHECK(tabs.select(10) && !tabs.select(10));
    CHECK(tabs.select(20) && tabs.select(10) && tabs.token==1 && tabs.activation==3);
    tabs.prune([](int i){ return i==0?10:0; });
    CHECK(tabs.select(20) && tabs.token==3);
    tabs.invalidate(20);
    CHECK(tabs.select(20) && tabs.token==4);
    tabs.invalidate(0);
    CHECK(tabs.select(10) && tabs.token==5);
    CHECK(tabs.select(0) && tabs.open.empty());
    return 0;
}
