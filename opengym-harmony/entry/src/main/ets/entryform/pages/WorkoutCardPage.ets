/*
 * WorkoutCardPage — the desktop card: this week's training as a heatmap.
 *
 * Seven cells, one per day of the week (周一 to 周日): the colour is the app's accent, the deeper
 * the more volume that day, the past-but-rested days stay a faint grey, and the days still to come
 * are the faintest of all. Today is ringed with the accent so a glance knows where the week is.
 *
 * The data arrives through the card's LocalStorage (written by WorkoutCardFormAbility as a
 * formBindingData): `title`, `subtitle`, `accent` are plain strings, and `heat` is a JSON string of
 * seven { iso, label, trained, volume, isToday, future }. The card runs in its own process and its
 * own ArkTS sandbox, so nothing here can reach the app; it only draws what the snapshot says.
 */

interface HeatDay {
  iso: string;
  label: string;
  trained: boolean;
  volume: number;
  isToday: boolean;
  future: boolean;
  alpha: number;
}

@Entry
@Component
struct WorkoutCardPage {
  @LocalStorageProp('title') title: string = '本周运动';
  @LocalStorageProp('subtitle') subtitle: string = '';
  @LocalStorageProp('accent') accent: string = '#a3e635';
  @LocalStorageProp('heat') heat: string = '[]';
  @State week: HeatDay[] = [];

  aboutToAppear(): void {
    this.decode();
  }

  /** Parse the snapshot and work out each cell's depth from the week's biggest day. */
  private decode(): void {
    let list: HeatDay[] = [];
    try {
      const raw: HeatDay[] = JSON.parse(this.heat) as HeatDay[];
      list = raw ?? [];
    } catch (e) {
      list = [];
    }
    let max: number = 0;
    for (const d of list) {
      if (d.volume > max) {
        max = d.volume;
      }
    }
    const out: HeatDay[] = [];
    for (const d of list) {
      let alpha: number = 0.18;
      if (d.future) {
        alpha = 0.10;
      } else if (d.trained) {
        alpha = max > 0 ? 0.35 + 0.65 * (d.volume / max) : 0.9;
      }
      out.push({
        iso: d.iso,
        label: d.label,
        trained: d.trained,
        volume: d.volume,
        isToday: d.isToday,
        future: d.future,
        alpha: alpha
      });
    }
    this.week = out;
  }

  /** The fill: accent for a day that trained, grey otherwise; the future is faintest. */
  private fill(d: HeatDay): string {
    if (d.trained) {
      return this.accent;
    }
    return '#8A8A8E';
  }

  build() {
    Column() {
      Row() {
        Text(this.title)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor('#E6000000')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Blank()
        Text(this.subtitle)
          .fontSize(11)
          .fontColor('#99000000')
          .maxLines(1)
      }
      .width('100%')
      .margin({ bottom: 8 })

      Row() {
        ForEach(this.week, (d: HeatDay) => {
          Column({ space: 3 }) {
            Column()
              .width(15)
              .height(15)
              .borderRadius(4)
              .backgroundColor(this.fill(d))
              .opacity(d.alpha)
              .border({ width: d.isToday ? 1 : 0, color: d.isToday ? this.accent : '#00000000' })
            Text(d.label)
              .fontSize(9)
              .fontColor('#66000000')
              .textAlign(TextAlign.Center)
          }
        }, (d: HeatDay) => d.iso)
      }
      .width('100%')
      .justifyContent(FlexAlign.SpaceBetween)
    }
    .width('100%')
    .height('100%')
    .padding(12)
    .justifyContent(FlexAlign.Center)
  }
}
