import QtQuick
import QtQuick.Shapes

// Original simplified vector Spider-Man-inspired emblem for the launcher button.
Item {
    id: root

    property color color: "#f3f1f0"
    property int size: 16

    implicitWidth: size
    implicitHeight: size
    width: size
    height: size

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        // Sleek geometric cephalothorax + pointed abdomen
        ShapePath {
            fillColor: root.color
            strokeColor: "transparent"
            strokeWidth: 0
            startX: 12; startY: 6.5

            PathSvg {
                path: "M 12 6.4 L 13.7 8.4 L 13.1 10.6 L 14.3 13.3 L 12 18.8 L 9.7 13.3 L 10.9 10.6 L 10.3 8.4 Z"
            }
        }

        // 8 symmetrical articulated arachnid legs
        ShapePath {
            fillColor: "transparent"
            strokeColor: root.color
            strokeWidth: 1.45
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            PathSvg {
                path: "M 10.6 8.8 L 7.2 5.4 L 5.4 2.4 " +
                      "M 13.4 8.8 L 16.8 5.4 L 18.6 2.4 " +
                      "M 10.4 10.2 L 5.4 8.2 L 3.0 5.4 " +
                      "M 13.6 10.2 L 18.6 8.2 L 21.0 5.4 " +
                      "M 10.5 11.7 L 5.2 13.6 L 3.2 17.6 " +
                      "M 13.5 11.7 L 18.8 13.6 L 20.8 17.6 " +
                      "M 10.8 13.0 L 7.2 16.6 L 5.6 21.2 " +
                      "M 13.2 13.0 L 16.8 16.6 L 18.4 21.2"
            }
        }

        transform: Scale {
            xScale: root.width / 24.0
            yScale: root.height / 24.0
        }
    }
}
