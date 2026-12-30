#include <string>
#include <vector>
#include <map>
int f17(int x) { std::map<int, std::string> m; m[x] = std::to_string(x + 17); std::vector<int> v(10, x); return int(m.size()) + v[3]; }
