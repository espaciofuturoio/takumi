//! espaciofuturo fork: a projected box keeps the flat pixels that lie outside the viewport and
//! project into it.

use takumi::{prelude::*, render};

const WIDTH: usize = 270;
const HEIGHT: usize = 480;

/// The columns and rows the white box of `css` covers on a black viewport: `[left, top, right, bottom]`.
fn painted(css: &str) -> [usize; 4] {
  let node = Node::from_html(
    "<div class='stage'><div class='card'><div class='photo'></div></div></div>",
    FromHtmlOptions::builder()
      .presets(StylePresets::empty())
      .build(),
  )
  .unwrap();
  let css = format!(
    ".stage {{ position: absolute; left: 0; top: 0; width: 100%; height: 100%; overflow: hidden; background: black; }}
     .card {{ position: absolute; overflow: hidden; {css} }}
     .photo {{ position: absolute; left: 0; top: 0; width: 100%; height: 100%; background: white; }}"
  );
  let fonts = Fonts::default();
  let bitmap = render(
    RenderOptions::builder()
      .viewport(Viewport::new((WIDTH as u32, HEIGHT as u32)))
      .node(node)
      .stylesheet(StyleSheet::parse(&css).unwrap().into())
      .fonts(&fonts)
      .build(),
  )
  .unwrap();
  let pixels = bitmap.as_raw().as_chunks::<4>().0;
  let mut out = [WIDTH, HEIGHT, 0, 0];

  for (index, pixel) in pixels.iter().enumerate() {
    if pixel[0] > 128 {
      let (x, y) = (index % WIDTH, index / WIDTH);
      out = [
        out[0].min(x),
        out[1].min(y),
        out[2].max(x + 1),
        out[3].max(y + 1),
      ];
    }
  }

  out
}

fn assert_close(actual: [usize; 4], expected: [usize; 4], what: &str) {
  for (a, e) in actual.iter().zip(expected) {
    assert!(
      a.abs_diff(e) <= 2,
      "{what}: painted {actual:?}, expected {expected:?}"
    );
  }
}

/// A 406x528 box centred on a 270x480 viewport, drawn at 0.6 and turned 20 degrees: the near (left)
/// edge lands 117.5 px from the centre and is 325 px tall, the far one lands 111.5 px from it.
#[test]
fn a_box_larger_than_the_viewport_is_whole_when_projected_smaller() {
  let frame = "left: -68px; top: -24px; width: 406px; height: 528px;";

  assert_close(
    painted(&format!("{frame} transform: scale(0.6);")),
    [13, 82, 257, 398],
    "affine",
  );
  assert_close(
    painted(&format!(
      "{frame} transform: perspective(1600px) rotateY(20deg) scale(0.6);"
    )),
    [18, 77, 246, 403],
    "projective",
  );
}

/// The flat box lies wholly right of the viewport; its transform brings it in.
#[test]
fn a_box_outside_the_viewport_is_painted_when_projected_into_it() {
  assert_close(
    painted(
      "left: 600px; top: 100px; width: 100px; height: 100px;
       transform: perspective(1600px) translateX(-500px) rotateY(20deg);",
    ),
    [97, 99, 202, 201],
    "projective",
  );
}
