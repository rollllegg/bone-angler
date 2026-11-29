# 剧情模拟报告

- 案例：anubis, ash, clara, luca, orpheus, vera, victor, ward, wukong
- 世界预设：`world.hades_rampage` 为 false 和 true 各跑一遍。
- 抽样说明：药按正/负/零各抽样一次，叫破按成功/失败各抽样一次；用于验证可达性，不是完整组合数。

## anubis

- 终端路径：18
- 演出覆盖：6 / 52 个 step，9 条 cue
- 叫破身份：6 / 18

### 结局分布

| 结局 | 路径数 |
| --- | ---: |
| judged.all | 6 |
| judged.other | 6 |
| judged.zero | 6 |

### 选项覆盖

| 选择 | 出现次数 |
| --- | ---: |
| admit | 18 |
| 称心:0 | 6 |
| 称心:100 | 6 |
| 称心:50 | 6 |

## ash

- 终端路径：50
- 演出覆盖：0 / 13 个 step，0 条 cue
- 叫破身份：30 / 50

### 结局分布

| 结局 | 路径数 |
| --- | ---: |
| admitted.named | 30 |
| admitted.normal | 20 |

### 选项覆盖

| 选择 | 出现次数 |
| --- | ---: |
| admit | 50 |
| flute | 30 |
| whistle | 30 |

## clara

- 终端路径：40
- 演出覆盖：0 / 11 个 step，0 条 cue
- 叫破身份：20 / 40

### 结局分布

| 结局 | 路径数 |
| --- | ---: |
| admitted.named | 20 |
| admitted.normal | 20 |

### 选项覆盖

| 选择 | 出现次数 |
| --- | ---: |
| admit | 40 |
| braid | 24 |
| throat | 24 |

## luca

- 终端路径：16
- 演出覆盖：0 / 11 个 step，0 条 cue
- 叫破身份：8 / 16

### 结局分布

| 结局 | 路径数 |
| --- | ---: |
| admitted.named | 8 |
| admitted.normal | 8 |

### 选项覆盖

| 选择 | 出现次数 |
| --- | ---: |
| admit | 16 |
| hands | 8 |

## orpheus

- 终端路径：48
- 演出覆盖：4 / 4 个 step，12 条 cue
- 叫破身份：8 / 48
- 迷茫为正：32 / 48

### 结局分布

| 结局 | 路径数 |
| --- | ---: |
| accepted.clear | 4 |
| accepted.confused | 16 |
| accepted.reunion | 4 |
| refused | 24 |

### 选项覆盖

| 选择 | 出现次数 |
| --- | ---: |
| admit | 24 |
| lyre | 24 |
| refuse | 24 |

## vera

- 终端路径：20
- 演出覆盖：0 / 11 个 step，0 条 cue
- 叫破身份：12 / 20

### 结局分布

| 结局 | 路径数 |
| --- | ---: |
| admitted.named | 12 |
| admitted.normal | 8 |

### 选项覆盖

| 选择 | 出现次数 |
| --- | ---: |
| admit | 20 |
| crystal | 10 |

## victor

- 终端路径：50
- 演出覆盖：0 / 11 个 step，0 条 cue
- 叫破身份：30 / 50

### 结局分布

| 结局 | 路径数 |
| --- | ---: |
| admitted.named | 20 |
| admitted.normal | 20 |
| admitted.unserved | 10 |

### 选项覆盖

| 选择 | 出现次数 |
| --- | ---: |
| admit | 50 |
| neck | 30 |
| ribbon | 30 |

## ward

- 终端路径：50
- 演出覆盖：0 / 12 个 step，0 条 cue
- 叫破身份：30 / 50

### 结局分布

| 结局 | 路径数 |
| --- | ---: |
| admitted.named | 30 |
| admitted.normal | 20 |

### 选项覆盖

| 选择 | 出现次数 |
| --- | ---: |
| admit | 50 |
| arms | 30 |
| rope | 30 |

## wukong

- 终端路径：102
- 演出覆盖：6 / 6 个 step，17 条 cue
- 叫破身份：20 / 102
- 火气为正：20 / 102

### 结局分布

| 结局 | 路径数 |
| --- | ---: |
| admitted | 50 |
| calm | 2 |
| refused | 50 |

### 选项覆盖

| 选择 | 出现次数 |
| --- | ---: |
| admit | 50 |
| photo | 60 |
| refuse | 50 |
| staff | 60 |
