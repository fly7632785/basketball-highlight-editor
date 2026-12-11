from pathlib import Path
import shutil
import subprocess
import json

import pytest

from engine.python.basketball_engine.adapters import export
from engine.python.basketball_engine.adapters.portrait import (
    _crowd_observations, compose_portrait, portrait_filter, PortraitTracker, SAMPLE_FPS,
)
from engine.python.basketball_engine.adapters.portrait_tracks import Ball
from engine.python.basketball_engine.adapters.analysis import PipelineCancelled


def _ball(x):
    return [x-10, 400, x+10, 420]


@pytest.mark.parametrize("decoy_frames", [range(70), range(23, 41)])
def test_portrait_follows_play_across_a_short_gap_with_a_stationary_decoy(decoy_frames):
    rim = [1230, 365, 1270, 400]
    observations = []
    for i in range(70):
        balls = [Ball(1600, 600, 20, 20, .99)] if i in decoy_frames else []
        if i not in range(25, 36):
            balls.append(Ball(340 + 13 * i, 465, 20, 20, .55))
        observations.append(balls)

    plan = compose_portrait([], [[rim]] * 70, 1920, 1080, [6.8], ball_candidates=observations)
    centers = plan["centers"]
    half = plan["crop_width"] / 2
    assert all(abs(340 + 13 * i - x) <= half for i, x in enumerate(centers))
    assert plan["sources"][30] == "gap"
    assert all(x + half >= rim[2] and x - half <= rim[0] for x in centers[56:])
    assert plan["tracking_coverage"] == pytest.approx(59 / 70)


def test_portrait_pan_limits_fast_motion_and_ignores_a_lone_detection():
    fast = [640 + i * 90 for i in range(9)]
    plan = compose_portrait([_ball(x) for x in fast], [], 1920, 1080, [])
    centers, width = plan["centers"], plan["crop_width"]
    speed = [(b - a) * SAMPLE_FPS / width for a, b in zip(centers, centers[1:])]
    acceleration = [(b - a) * SAMPLE_FPS for a, b in zip(speed, speed[1:])]
    assert .8 < max(speed) <= 1.20001
    assert max(map(abs, acceleration)) <= 2.40001

    isolated = [1000.] * 12 + [1800.] + [1000.] * 12
    plan = compose_portrait([_ball(x) for x in isolated], [], 1920, 1080, [])
    assert plan["centers"] == pytest.approx([960.] * len(isolated))
    assert plan["tracking_coverage"] == 0


def test_sparse_clip_can_reacquire_ball_after_following_a_crowd_and_then_hold_hoop():
    hoop = [1030,475,1070,515]
    balls = [None]*120
    balls[42:54] = [_ball(700+i*13) for i in range(12)]
    players = [[550,540,620,700],[650,535,720,680]]
    people = [players if i % 2 == 0 and i < 80 else None for i in range(120)]
    plan = compose_portrait(balls,[[hoop]]*20,1920,1080,[],people=people)
    assert plan['tracking_coverage'] == .1
    assert [plan['sources'][i] for i in (8,48,71,104)] == ['crowd','ball','crowd','hoop']
    assert plan['centers'][8] < 700
    assert plan['centers'][-1] == pytest.approx(1050,abs=.12*606)
    assert max(abs(a-b) for a,b in zip(plan['centers'],plan['centers'][1:])) <= 1.20001*606/10


def test_crowd_favors_near_active_players_and_ignores_people_above_court():
    hoop = [980,440,1020,480]
    people = [
        [[900,500,960,640],[1300,520,1360,700],[1750,100,1800,300]],
        None,
        [[950,500,1010,640],[1300,520,1360,700],[1750,100,1800,300]],
    ]
    first, missing, second = _crowd_observations(people,hoop,1920,1080)
    assert missing is None
    assert 930 < first < 1130
    assert second < first  # the nearer mover outweights the stationary player


def test_crop_interpolates_and_handles_narrow_source():
    vf=portrait_filter([500,550,600],1920,1080)
    assert 'clip((t-0.000)*10,0,1)' in vf
    assert 'crop=606:1080' in vf
    assert 'scale=1080:1920' in vf
    assert 'crop=360:640' in portrait_filter([180],360,640)
    with pytest.raises(ValueError):
        portrait_filter([],1920,1080)


def test_original_does_not_construct_tracker(tmp_path,monkeypatch):
    def forbidden(*a,**k):
        pytest.fail('original export loaded tracking model')
    monkeypatch.setattr(PortraitTracker,'__init__',forbidden)
    monkeypatch.setattr(export,'run_encoded_ffmpeg',lambda build,path,*a,**k: (path.write_bytes(b'clip'),'libx264')[1])
    result=export.export_goal_clips([dict(source_path='source.mp4',event_time_ms=500,review_start_ms=0,review_end_ms=1000)],tmp_path,'separate')
    assert len(result['files'])==1


@pytest.mark.parametrize('effect,framing',[('none','portrait_916'), ('approach','portrait_916'),
                                           ('replay','portrait_916'), ('none','portrait_blur')])
def test_real_portrait_encode_preserves_audio_and_duration(tmp_path,monkeypatch,effect,framing):
    if not shutil.which('ffmpeg'):
        pytest.skip('ffmpeg unavailable')
    source=tmp_path/'source.mp4'
    subprocess.run(['ffmpeg','-v','error','-f','lavfi','-i','testsrc2=s=640x360:r=10:d=2',
                    '-f','lavfi','-i','sine=frequency=440:duration=2','-c:v','libx264','-c:a','aac',str(source)],check=True)
    monkeypatch.setattr(PortraitTracker,'__init__',lambda *a: None)
    # A 31 second moving crop used to exceed FFmpeg's expression depth.
    centers = [220 + i % 75 for i in range(310)]
    monkeypatch.setattr(PortraitTracker,'track',lambda *a: portrait_filter(centers,640,360))
    candidate=dict(source_path=str(source),event_time_ms=1200,review_start_ms=0,review_end_ms=2000,
                   width=640,height=360,fps=10,has_audio=True,trail=[[290,100],[320,150]],rim={'x':320,'y':140,'width':30})
    result=export.export_goal_clips([candidate],tmp_path/'out','separate',effect=effect,framing=framing)
    info=json.loads(subprocess.check_output(['ffprobe','-v','error','-show_streams','-show_format','-of','json',result['files'][0]]))
    video=next(s for s in info['streams'] if s['codec_type']=='video')
    assert (video['width'],video['height'])==(1080,1920)
    assert any(s['codec_type']=='audio' for s in info['streams'])
    assert abs(float(info['format']['duration'])-result['duration_ms']/1000)<.25


def test_invalid_framing_rejected_before_work(tmp_path):
    with pytest.raises(ValueError,match='INVALID_EXPORT_FRAMING'):
        export.export_goal_clips([],tmp_path,'separate',framing='unknown')


@pytest.mark.parametrize('fps,expected_reads', [(30, 10), (2, 2)])
def test_tracker_samples_ten_fps_uses_detected_rim_and_releases_on_cancel(monkeypatch, fps, expected_reads):
    import cv2
    from basketball_highlight.onnx_detector import Box, Result
    class Capture:
        released = False
        reads = 0
        def isOpened(self): return True
        def get(self, key):
            return {cv2.CAP_PROP_FRAME_WIDTH:1920, cv2.CAP_PROP_FRAME_HEIGHT:1080, cv2.CAP_PROP_FPS:fps, cv2.CAP_PROP_POS_MSEC:0}[key]
        def set(self,*args): pass
        def grab(self): return True
        def read(self):
            self.reads += 1
            return True, object()
        def release(self): self.released = True
    capture=Capture()
    monkeypatch.setattr(cv2,'VideoCapture',lambda *args:capture)
    class Model:
        calls=0
        def predict(self,*a,**k):
            self.calls+=1
            assert k["imgsz"] == 1280
            return [Result([Box(1,.9,[1400,300,1600,340])],{0:'ball',1:'hoop'})]
    tracker=PortraitTracker.__new__(PortraitTracker)
    tracker.model=Model();tracker.device='cpu'
    candidate=dict(source_path='source.mp4',review_start_ms=1000,review_end_ms=2000)
    result=tracker.track(candidate)
    assert tracker.model.calls==10
    assert capture.reads==expected_reads
    assert result.startswith("crop=606:1080:x='1197.0000'")  # stationary crop at the hoop
    assert capture.released
    capture.released=False
    with pytest.raises(PipelineCancelled):
        tracker.track(candidate,cancel_check=lambda:True)
    assert capture.released


@pytest.mark.parametrize('framing', ['portrait_916', 'portrait_blur'])
def test_portrait_service_checkpoint_retry_preserves_framing(tmp_path,monkeypatch,framing):
    from tests.test_export_job_validation import setup_export,wait_job
    service,store,source,payload=setup_export(tmp_path)
    observed=[]
    def fail_export(*args,**kwargs):
        observed.append(kwargs.get('framing'))
        raise OSError('intentional encode failure')
    import engine.python.basketball_engine.service as module
    monkeypatch.setattr(module,'export_goal_clips',fail_export)
    try:
        payload['framing']=framing
        job=service.start_export(payload)['job']
        assert wait_job(store,job['id'])['state']=='failed'
        assert service._decode_checkpoint(store.get_job(job['id']))['framing']==framing
        retry=service.retry_export(dict(project_root=str(store.root),job_id=job['id']))['job']
        assert wait_job(store,retry['id'])['state']=='failed'
        assert observed==[framing,framing]
    finally:
        service.shutdown()


def test_composition_rejects_floor_logo_and_preserves_hoop_at_each_goal():
    from engine.python.basketball_engine.adapters.portrait import compose_portrait, plausible_ball
    assert not plausible_ball([478,864,823,1010],1920)
    hoop = [980,580,1020,610]
    balls = [[600+i*5,600,620+i*5,620] for i in range(90)]
    plan = compose_portrait(balls,[[hoop]]*90,1920,1440,[2,7])
    assert plan['mode']=='crop'
    assert (plan['crop_width'], plan['crop_height'], plan['crop_y']) == (810, 1440, 0)
    for i,cx in enumerate(plan['centers']):
        if .8 <= i/SAMPLE_FPS <= 3 or 5.8 <= i/SAMPLE_FPS <= 8:
            assert cx-plan['crop_width']/2 <= hoop[0]
            assert cx+plan['crop_width']/2 >= hoop[2]
    assert plan['crop_y'] <= hoop[1] < hoop[3] <= plan['crop_y']+plan['crop_height']

    for observations in ([None]*90, [[478,864,823,1010]]*90):
        hold = compose_portrait(observations, [[hoop]]*90, 2688, 1512, 7)
        assert (hold['crop_width'], hold['crop_height'], hold['crop_y']) == (850, 1512, 0)
        assert hold['centers'] == pytest.approx([1000] * 90, rel=0, abs=1e-9)
        assert hold['filter'].startswith('crop=850:1512')
    sparse = [None] * 90
    sparse[-2:] = [[1200, 600, 1220, 620]] * 2
    assert compose_portrait(sparse, [], 1920, 1080, 7)['sources'] == ['hoop'] * 90
    assert compose_portrait([None]*90, [], 1920, 1080, 7)['centers'] == pytest.approx([960] * 90, rel=0, abs=1e-9)


def test_portrait_merge_keeps_shot_times_from_all_candidates():
    source = dict(source_path='court.mp4', review_start_ms=0, review_end_ms=2000,
                  event_time_ms=500, manual=True)
    clips = [source, dict(source, manual=False, event_time_ms=1900),
             dict(source, manual=False, review_start_ms=1500, review_end_ms=4000,
                  event_time_ms=3200)]
    [merged] = export.merge_overlapping_candidates(clips, keep_portrait_events=True)
    assert merged['portrait_events_ms'] == [1900, 3200]



def test_tracker_uses_source_timestamps_for_variable_frame_rate(monkeypatch):
    import cv2
    from basketball_highlight.onnx_detector import Result

    timestamps = [1., 1.04, 1.08, 1.12, 1.19, 1.28, 1.31]

    class Capture:
        index = -1

        def isOpened(self): return True
        def set(self, *args): pass
        def release(self): pass
        def get(self, key):
            if key == cv2.CAP_PROP_POS_MSEC:
                return timestamps[self.index] * 1000
            return {cv2.CAP_PROP_FRAME_WIDTH: 1920, cv2.CAP_PROP_FRAME_HEIGHT: 1080,
                    cv2.CAP_PROP_FPS: 30}[key]
        def grab(self):
            self.index += 1
            return self.index < len(timestamps)
        def retrieve(self): return True, self.index
        def read(self): return self.grab(), self.index

    frames = []

    class Model:
        def predict(self, frame, **kwargs):
            frames.append(frame)
            return [Result([], {})]

    monkeypatch.setattr(cv2, 'VideoCapture', lambda *args: Capture())
    tracker = PortraitTracker.__new__(PortraitTracker)
    tracker.model = Model()
    tracker.device = 'cpu'
    tracker.track(dict(source_path='source.mp4', review_start_ms=1000, review_end_ms=1400))
    assert frames == [0, 3, 4, 6]



def test_portrait_previews_share_models_but_not_clip_results(monkeypatch, tmp_path):
    from basketball_highlight import inference

    loads = []
    def load(path, device=None):
        loads.append(path)
        return object()

    monkeypatch.setattr(inference, "load_detector", load)
    monkeypatch.setattr(inference, "select_device", lambda *args: "cpu")
    monkeypatch.setattr(inference, "current_device", lambda: "cpu")
    monkeypatch.delenv("BHE_PORTRAIT_PERSON_MODEL", raising=False)
    path = tmp_path / "bball_model.pt"
    first, second = PortraitTracker(path), PortraitTracker(path)
    assert loads == [path]
    assert first.model is second.model
    first.last_composition = {"sources": ["ball"]}
    assert not hasattr(second, "last_composition")


def test_person_model_requires_an_existing_local_file(monkeypatch,tmp_path):
    from basketball_highlight import inference

    ball = tmp_path/'bball_model.pt'
    person = tmp_path/'local'/'yolo11n.pt'
    calls = []

    def load(path, device=None):
        calls.append((path,device))
        return object()

    monkeypatch.setattr(inference,'load_detector',load)
    monkeypatch.setattr(inference,'select_device',lambda *a: 'cpu')
    monkeypatch.setattr(inference,'current_device',lambda: 'cpu')
    monkeypatch.delenv('BHE_PORTRAIT_PERSON_MODEL',raising=False)
    assert PortraitTracker(ball).person_model is None
    assert calls == [(ball,None)]
    person.parent.mkdir()
    person.touch()
    assert PortraitTracker(ball).person_model is not None
    assert calls[-2:] == [(ball,None),(person,'cpu')]
    monkeypatch.setenv('BHE_PORTRAIT_PERSON_MODEL',str(tmp_path/'missing.pt'))
    assert PortraitTracker(ball).person_model is None


def test_crossings_choose_sustained_real_rim_and_guard_without_a_confirmed_goal():
    decoy = [410, 280, 458, 320]
    rim = [1475, 400, 1525, 450]
    brief = [970, 400, 1020, 450]
    rims = [[decoy, rim] if i % 3 == 0 else [decoy]*3 for i in range(75)]
    rims[20].extend([brief]*50)
    false_ball = [610, 310, 630, 330]
    balls = [false_ball]*75
    local = [[] for _ in balls]
    for i, y in [(18, 387), (20, 414), (22, 446)]:
        local[i] = [Ball(1500, y, 20, 20, .9)]
    players = [[500, 530, 555, 690], [620, 550, 680, 710]]
    plan = compose_portrait(balls,rims,1920,1080,[],people=[players]*75,local_balls=local)
    assert plan['rim'] == rim
    assert plan['crossings'] == [2.]
    assert all(plan['guarded'][8:31])
    assert all(abs(x-1500) <= plan['crop_width']/2-25 for x in plan['centers'][8:31])


def test_portrait_returns_toward_the_rim_after_a_long_ball_gap():
    rim = [920, 575, 970, 625]
    balls = [_ball(650+15*i) for i in range(42)] + [None]*40
    plan = compose_portrait(balls, [[rim]]*len(balls), 1920, 1080, [])
    assert plan["sources"][42:52] == ["gap"] * 10
    assert plan["sources"][52:] == ["hoop"] * 30
    assert abs(plan["centers"][-1] - 945) < abs(plan["centers"][41] - 945)


@pytest.mark.parametrize("occluded,device", [(False, "mps"), (True, "coreml")])
def test_portrait_tracker_keeps_the_ball_that_scored(monkeypatch, tmp_path, occluded, device):
    from basketball_highlight import inference
    from basketball_highlight.onnx_detector import Box, Result

    class Frame:
        def __init__(self, index):
            self.index = index
            self.left = 0
            self.top = 0

        def __getitem__(self, crop):
            frame = Frame(self.index)
            frame.top, frame.left = (axis.start for axis in crop)
            return frame

    class Model:
        def predict(self, frame, **kwargs):
            expected = ("mps", 1280) if kwargs["conf"] == .15 else (device, 640)
            assert (kwargs["device"], kwargs["imgsz"]) == expected
            i = frame.index
            shots = {28: 387, 29: 401, 30: 414, 31: 431, 32: 446}
            boxes = [(1, .9, (520, 400, 580, 450))]
            if not occluded or not 45 <= i < 63:
                y = shots.get(i, 600 if i > 32 or i < 23 else 380)
                boxes.append((0, .75, (538, y - 12, 562, y + 12)))
            if i >= 43:
                boxes.append((0, .98, (1338, 592, 1362, 616)))
            return [Result([
                Box(kind, confidence, [x1 - frame.left, y1 - frame.top,
                                       x2 - frame.left, y2 - frame.top])
                for kind, confidence, (x1, y1, x2, y2) in boxes
                if frame.left <= x1 and frame.top <= y1
                and (frame.left == 0 or x1 < frame.left + 400)
            ], {0: "ball", 1: "rim"})]

    class Capture:
        def isOpened(self):
            return True

        def get(self, key):
            return {3: 1920, 4: 1080, 5: 30}[key]

        def release(self):
            pass

    monkeypatch.setattr("cv2.VideoCapture", lambda *_: Capture())
    active = device

    def select(requested, _model_path):
        nonlocal active
        active = device if requested == "auto" else requested
        return active

    monkeypatch.setattr(inference, "select_device", select)
    monkeypatch.setattr(inference, "load_detector", lambda *args: Model())
    monkeypatch.setattr(inference, "current_device", lambda: active)
    tracker = PortraitTracker(tmp_path / "bball_model.pt")
    monkeypatch.setattr(tracker, "_sample_frames", lambda *_: enumerate(map(Frame, range(100))))
    tracker.track(dict(source_path="source.mp4", event_time_ms=3000,
                       review_start_ms=0, review_end_ms=10000))
    assert max(tracker.last_composition["centers"]) < 650
    assert tracker.last_composition["crossings"] == pytest.approx([3.], abs=.11)


def test_portrait_reacquires_the_ball_after_a_long_manual_gap():
    samples = [_ball(450 + 5*i) for i in range(18)] + [None]*34 + [_ball(1250 + 5*i) for i in range(38)]
    plan = compose_portrait(samples, [], 1920, 1440, [])

    assert plan["centers"][5] < 650
    assert plan["centers"][-1] > 1250


def test_portrait_keeps_an_observed_ball_when_the_event_time_is_early():
    rim = [975, 550, 1025, 600]
    samples = [
        Ball(1512 + 2 * i, 420, 24, 24, .9) if i < 20
        else Ball(max(1000, 1550 - 50 * (i - 19)), 420 if i < 29 else 490 + 30 * (i - 29),
                  24, 24, .9)
        for i in range(40)
    ]
    plan = compose_portrait([], [[rim]] * len(samples), 1920, 1440, [2.2],
                            ball_candidates=[[ball] for ball in samples],
                            event_rims={2200: Ball.from_box(rim)})

    assert plan["tracking_coverage"] > .5
    assert abs(plan["centers"][18] - 1550) < plan["crop_width"] / 2


def test_portrait_prefers_a_stable_current_rim_when_no_ball_is_visible():
    rim = [1425, 550, 1475, 600]
    plan = compose_portrait([None] * 60, [[rim]] * 60, 1920, 1440, [3],
                            event_rims={3000: Ball.from_box([475, 550, 525, 600])})

    assert plan["centers"] == pytest.approx([1450] * 60)


@pytest.mark.parametrize("local_only", [False, True])
def test_portrait_keeps_detected_crossing_when_event_time_is_offset(local_only):
    left = Ball(500, 575, 52, 44, .9)
    right = Ball(1450, 575, 52, 44, .9)
    event = 5000 if local_only else 2200
    passage = (
        {i: 455 + 19 * (i - 13) for i in range(13, 23)}
        if local_only else {29: 510, 30: 550, 31: 604, 32: 640}
    )
    full, local = [], []
    for i in range(76):
        shot = [Ball(500, passage[i], 24, 24, .98)] if i in passage else []
        full.append([Ball(1450, 335, 24, 24, .94)] + ([] if local_only else shot))
        local.append(shot if local_only else [])
    plan = compose_portrait(
        [], [[left.box] if local_only else [right.box, left.box]] * len(full),
        1920, 1440, [event / 1000], ball_candidates=full, local_balls=local,
        event_rims={event: left},
    )
    frame = 19 if local_only else 30
    assert abs(plan["centers"][frame] - 500) < 405
    assert plan["crossings"] == pytest.approx([1.9 if local_only else 3.0], abs=.11)


def test_portrait_holds_the_basket_when_the_shot_ball_is_missing():
    left = Ball(500, 575, 52, 44, .9)
    samples = [
        [Ball(1450, 335, 24, 24, .94)]
        + ([Ball(500, 510, 24, 24, .55)] if i < 22 or i >= 43 else [])
        for i in range(64)
    ]
    plan = compose_portrait([], [[left.box]] * len(samples), 1920, 1440, [3.2],
                            ball_candidates=samples, event_rims={3200: left})

    assert abs(plan["centers"][32] - 500) < 405
    assert plan["sources"][32] == "hoop"
