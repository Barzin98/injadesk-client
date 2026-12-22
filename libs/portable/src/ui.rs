use native_windows_gui as nwg;
use nwg::NativeUi;
use std::cell::RefCell;
use std::sync::atomic::{AtomicBool, Ordering};

const SPLASH_GIF: &[u8] = include_bytes!("./res/splash.gif");
const SPLASH_WIDTH: i32 = 420;
const SPLASH_HEIGHT: i32 = 176;
const BG_COLOR: [u8; 3] = [248, 250, 252];
const GIF_DELAY_MS: u64 = 42;

static SHOULD_CLOSE: AtomicBool = AtomicBool::new(false);

#[derive(Default)]
pub struct SplashApp {
    window: nwg::Window,
    splash_image: nwg::ImageFrame,
    layout: nwg::GridLayout,
    timer: nwg::AnimationTimer,
    decoder: nwg::ImageDecoder,
    gif_index: RefCell<usize>,
    gif_images: RefCell<Vec<nwg::Bitmap>>,
}

impl SplashApp {
    fn exit(&self) {
        self.timer.stop();
        self.window.set_visible(false);
        nwg::stop_thread_dispatch();
    }

    fn load_gif(&self) -> Result<(), nwg::NwgError> {
        let image_source = self.decoder.from_stream(SPLASH_GIF)?;
        for frame_index in 0..image_source.frame_count() {
            let image_data = image_source.frame(frame_index)?;
            let bmp = image_data.as_bitmap()?;
            self.gif_images.borrow_mut().push(bmp);
        }
        Ok(())
    }

    fn update_gif(&self) -> Result<(), nwg::NwgError> {
        let images = self.gif_images.borrow();
        if images.is_empty() {
            return Err(nwg::NwgError::ImageDecoderError(
                -1,
                "no splash gif frames".to_string(),
            ));
        }
        let image_index = *self.gif_index.borrow() % images.len();
        self.splash_image.set_bitmap(Some(&images[image_index]));
        *self.gif_index.borrow_mut() = (image_index + 1) % images.len();
        Ok(())
    }

    fn start_timer(&self) {
        self.timer.start();
    }
}

mod splash_app_ui {
    use super::*;
    use native_windows_gui as nwg;
    use nwg::{Event, GridLayoutItem};
    use std::cell::RefCell;
    use std::ops::Deref;
    use std::rc::Rc;

    pub struct SplashAppUi {
        inner: Rc<SplashApp>,
        default_handler: RefCell<Vec<nwg::EventHandler>>,
    }

    impl nwg::NativeUi<SplashAppUi> for SplashApp {
        fn build_ui(mut data: SplashApp) -> Result<SplashAppUi, nwg::NwgError> {
            data.decoder = nwg::ImageDecoder::new()?;
            let window_size = (SPLASH_WIDTH, SPLASH_HEIGHT);

            nwg::Window::builder()
                .flags(nwg::WindowFlags::POPUP | nwg::WindowFlags::VISIBLE)
                .size(window_size)
                .center(true)
                .title("inJaDesk - Loading")
                .build(&mut data.window)?;

            nwg::ImageFrame::builder()
                .parent(&data.window)
                .size(window_size)
                .background_color(Some(BG_COLOR))
                .build(&mut data.splash_image)?;

            nwg::AnimationTimer::builder()
                .parent(&data.window)
                .interval(std::time::Duration::from_millis(GIF_DELAY_MS))
                .build(&mut data.timer)?;

            let ui = SplashAppUi {
                inner: Rc::new(data),
                default_handler: Default::default(),
            };

            nwg::GridLayout::builder()
                .parent(&ui.window)
                .spacing(0)
                .margin([0, 0, 0, 0])
                .max_column(Some(1))
                .max_row(Some(1))
                .child_item(GridLayoutItem::new(&ui.splash_image, 0, 0, 1, 1))
                .build(&ui.layout)?;

            let evt_ui = Rc::downgrade(&ui.inner);
            let handle_events = move |evt, _evt_data, _handle| {
                if let Some(evt_ui) = evt_ui.upgrade().as_mut() {
                    match evt {
                        Event::OnWindowClose => {
                            evt_ui.exit();
                        }
                        Event::OnTimerTick => {
                            if SHOULD_CLOSE.load(Ordering::Relaxed) {
                                evt_ui.exit();
                                return;
                            }
                            if let Err(e) = evt_ui.update_gif() {
                                eprintln!("{:?}", e);
                            }
                        }
                        _ => {}
                    }
                }
            };

            ui.default_handler
                .borrow_mut()
                .push(nwg::full_bind_event_handler(
                    &ui.window.handle,
                    handle_events,
                ));

            Ok(ui)
        }
    }

    impl Drop for SplashAppUi {
        fn drop(&mut self) {
            let mut handlers = self.default_handler.borrow_mut();
            for handler in handlers.drain(0..) {
                nwg::unbind_event_handler(&handler);
            }
        }
    }

    impl Deref for SplashAppUi {
        type Target = SplashApp;

        fn deref(&self) -> &SplashApp {
            &self.inner
        }
    }
}

fn ui() -> Result<(), nwg::NwgError> {
    if SHOULD_CLOSE.load(Ordering::Acquire) {
        return Ok(());
    }
    nwg::init()?;
    let app = SplashApp::build_ui(Default::default())?;
    app.load_gif()?;
    if SHOULD_CLOSE.load(Ordering::Acquire) {
        app.exit();
        return Ok(());
    }
    let _ = app.update_gif();
    app.start_timer();
    nwg::dispatch_thread_events();
    Ok(())
}

pub fn setup() {
    SHOULD_CLOSE.store(false, Ordering::Release);
    std::thread::spawn(move || {
        if let Err(e) = ui() {
            eprintln!("{:?}", e);
        }
    });
}

/// Gracefully hides and closes the branded splash window so it never lingers
/// or overlaps the launched Installer or Main Window.
pub fn close() {
    SHOULD_CLOSE.store(true, Ordering::Release);
}
